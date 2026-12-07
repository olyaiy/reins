import AppKit
import SwiftUI

/// When the chat itself last moved under your hand, so a box inside it
/// doesn't grab a scroll that was meant for the chat.
@MainActor enum ChatScrolling {
    static var live = false
    static var lastMoved: TimeInterval = 0
    static var settled: Bool { !live && CACurrentMediaTime() - lastMoved > 0.3 }
}

/// Long text in a short box that scrolls on its own, selectable.
///
/// It only takes a scroll that starts on it while the chat is still. A
/// flick of the chat that passes over it, momentum included, carries on
/// scrolling the chat.
struct ScrollingText: NSViewRepresentable {
    let text: String
    var color: Color
    var fontSize: CGFloat = 11.5
    var maxHeight: CGFloat = 180

    func makeNSView(context: Context) -> InnerScroll {
        let scroll = InnerScroll()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        let view = NSTextView(usingTextLayoutManager: false)
        view.isEditable = false
        view.isSelectable = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        scroll.documentView = view
        return scroll
    }

    func updateNSView(_ scroll: InnerScroll, context: Context) {
        guard let view = scroll.documentView as? NSTextView else { return }
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        let ink = NSColor(color)
        if view.string != text || scroll.lastColor != ink {
            scroll.lastColor = ink
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 2
            view.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: [
                .font: font, .foregroundColor: ink, .paragraphStyle: paragraph,
            ]))
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView scroll: InnerScroll, context: Context) -> CGSize? {
        guard let view = scroll.documentView as? NSTextView, let layout = view.layoutManager,
              let container = view.textContainer else { return nil }
        let width = proposal.width ?? 400
        if abs(container.size.width - width) > 0.5 {
            container.size = NSSize(width: width, height: .greatestFiniteMagnitude)
        }
        layout.ensureLayout(for: container)
        let height = ceil(layout.usedRect(for: container).height)
        return CGSize(width: width, height: min(height, maxHeight))
    }
}

final class InnerScroll: NSScrollView {
    var lastColor: NSColor?
    /// Whether the scroll gesture under way is this box's.
    private var ownsGesture = false

    override func scrollWheel(with event: NSEvent) {
        let fits = (documentView?.frame.height ?? 0) <= contentView.bounds.height + 1
        if event.phase.contains(.began) || event.phase.contains(.mayBegin) {
            ownsGesture = !fits && ChatScrolling.settled
        } else if event.phase.isEmpty && event.momentumPhase.isEmpty {
            // A mouse wheel: no gestures, just the chat's state now.
            ownsGesture = !fits && ChatScrolling.settled
        }
        if ownsGesture {
            super.scrollWheel(with: event)
        } else {
            nextResponder?.scrollWheel(with: event)
        }
    }
}
