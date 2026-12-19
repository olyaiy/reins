import AppKit
import SwiftUI

/// Shows SwiftUI content in its own borderless window, pinned to the view
/// it's attached to, while `isOpen` is true.
///
/// Built into the page, a large panel makes every open and close re-lay out
/// the whole window, re-gather its drop targets and walk all of its focus
/// responders, which takes most of a second on a long chat. In a child
/// window of its own the panel has its own small view graph: the page only
/// sees a flag change.
struct FloatingPanel<Content: View>: NSViewRepresentable {
    @Binding var isOpen: Bool
    /// Opens above the anchor rather than below it.
    var upward: Bool
    /// Where the panel's trailing edge sits, from the anchor's trailing edge.
    var trailingInset: CGFloat = 0
    /// Room between the anchor and the panel.
    var gap: CGFloat = 6
    /// Built by the caller as it draws, so whatever the content reads
    /// (favourites, the chat's model) redraws it when it changes.
    var content: Content

    /// Clear room around the content for its shadow. Clicks on it fall
    /// through to the window below, since it's fully transparent.
    static var margin: CGFloat { 40 }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = AnchorView()
        view.coordinator = context.coordinator
        return view
    }

    func updateNSView(_ anchor: NSView, context: Context) {
        let coordinator = context.coordinator
        coordinator.close = { isOpen = false }
        guard isOpen else {
            coordinator.hide()
            // Build the panel once, out of sight, soon after the page
            // appears, so even the first opening is quick.
            if FloatingPanelStore.panel == nil {
                coordinator.warmSoon(AnyView(content.padding(Self.margin)))
            }
            return
        }
        let root = AnyView(content.padding(Self.margin))
        coordinator.show(root, from: anchor, upward: upward, trailingInset: trailingInset, gap: gap)
    }

    static func dismantleNSView(_ anchor: NSView, coordinator: Coordinator) {
        coordinator.hide(animated: false)
    }

    /// Tells the coordinator when the anchor moves, so the panel follows.
    final class AnchorView: NSView {
        weak var coordinator: Coordinator?
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            coordinator?.reposition()
        }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { coordinator?.hide(animated: false) }
        }
    }

    @MainActor final class Coordinator {
        private weak var anchor: NSView?
        private var upward = true
        private var trailingInset: CGFloat = 0
        private var gap: CGFloat = 6
        private var observers: [NSObjectProtocol] = []
        /// Whether this coordinator has the panel out.
        private var showing = false
        var close: () -> Void = {}

        private var panel: FloatingPanelStore.Panel? { FloatingPanelStore.panel }
        private var host: NSHostingController<AnyView>? { FloatingPanelStore.host }

        func show(_ root: AnyView, from anchor: NSView, upward: Bool, trailingInset: CGFloat, gap: CGFloat) {
            self.anchor = anchor
            self.upward = upward
            self.trailingInset = trailingInset
            self.gap = gap
            guard let parent = anchor.window else { return }

            if showing, let host {
                // Already open: just pass on the new content.
                host.rootView = root
                reposition()
                return
            }

            // One panel, made once and kept: reopening only updates what
            // changed instead of building every row and laying it all out again.
            let (panel, host) = FloatingPanelStore.make(root)
            host.rootView = root
            panel.onEscape = { [weak self] in self?.close() }
            panel.appearance = parent.appearance
            FloatingPanelStore.generation += 1
            showing = true

            reposition()
            panel.alphaValue = 0
            parent.addChildWindow(panel, ordered: .above)
            // The panel doesn't activate Reins, so only take the keyboard
            // when Reins is already in front; otherwise typing meant for
            // another app would land in the picker's search.
            if NSApp.isActive { panel.makeKey() }
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.07
                panel.animator().alphaValue = 1
            }

            // Leaving the app, or the window closing, puts the panel away.
            let center = NotificationCenter.default
            observers = [
                center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.close() }
                },
                center.addObserver(forName: NSWindow.willCloseNotification, object: parent, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.hide(animated: false) }
                },
            ]
        }

        private var warming = false

        func warmSoon(_ root: AnyView) {
            guard !warming else { return }
            warming = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                FloatingPanelStore.warm(root)
            }
        }

        /// Pins the panel to the anchor: trailing edges lined up, above or below it.
        func reposition() {
            guard showing, let panel, let host, let anchor, let window = anchor.window else { return }
            let size = host.sizeThatFits(in: CGSize(width: 4000, height: 4000))
            let rect = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
            let margin = FloatingPanel.margin
            let x = rect.maxX - trailingInset - size.width + margin
            let y = upward ? rect.maxY + gap - margin : rect.minY - gap - size.height + margin
            let frame = NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height)
            if panel.frame != frame { panel.setFrame(frame, display: true) }
        }

        func hide(animated: Bool = true) {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard showing, let panel else { return }
            showing = false
            let parent = panel.parent
            // Typing goes back to the page.
            if panel.isKeyWindow { parent?.makeKey() }
            let generation = FloatingPanelStore.generation
            let finish: @MainActor () -> Void = {
                // Opened again meanwhile: leave it be.
                guard FloatingPanelStore.generation == generation else { return }
                parent?.removeChildWindow(panel)
                panel.orderOut(nil)
            }
            guard animated else { return finish() }
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.1
                panel.animator().alphaValue = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) { finish() }
        }
    }
}

/// The one floating panel, kept between openings.
@MainActor enum FloatingPanelStore {
    static var panel: Panel?
    static var host: NSHostingController<AnyView>?
    /// Counts openings, so a slow close can't hide a panel that's open again.
    static var generation = 0

    /// Makes the panel and draws it once, invisible and off screen, so its
    /// views and layout are ready before the first time it's wanted.
    static func warm(_ root: AnyView) {
        guard panel == nil else { return }
        let (panel, host) = make(root)
        let size = host.sizeThatFits(in: CGSize(width: 4000, height: 4000))
        panel.alphaValue = 0
        panel.setFrame(NSRect(x: -20000, y: -20000, width: size.width, height: size.height), display: false)
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
        DispatchQueue.main.async {
            // Unless it was opened for real meanwhile.
            if panel.parent == nil { panel.orderOut(nil) }
        }
    }

    static func make(_ root: AnyView) -> (Panel, NSHostingController<AnyView>) {
        if let panel, let host { return (panel, host) }
        let host = NSHostingController(rootView: root)
        host.sizingOptions = []
        let panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.contentView = host.view
        self.panel = panel
        self.host = host
        return (panel, host)
    }

    /// A borderless panel that can still take typing, so the content's
    /// search field works.
    final class Panel: NSPanel {
        var onEscape: () -> Void = {}
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
        override func cancelOperation(_ sender: Any?) { onEscape() }
    }
}
