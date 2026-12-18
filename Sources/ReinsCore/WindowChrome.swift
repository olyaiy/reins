import AppKit
import SwiftUI

/// Layout constants for the top of the window. The traffic lights, the
/// sidebar's top row and every well header share one centre line.
enum Chrome {
    /// Gap between the window edge and the wells.
    static let inset: CGFloat = 8
    /// Height of the sidebar's top row and of each well header.
    static let headerHeight: CGFloat = 44
    /// Where the traffic lights sit, measured from the top of the window.
    static var lightsCenterY: CGFloat { inset + headerHeight / 2 }
    /// Left edge of the first traffic light.
    static let lightsLeading: CGFloat = 18
    /// Space a header leaves for the traffic lights when the sidebar is hidden.
    static let lightsClearance: CGFloat = 74
}

/// Moves the window's traffic lights onto the shared centre line. AppKit
/// lays the title bar out again on resize and full screen, so this
/// re-applies the position after each of those.
struct WindowChrome: NSViewRepresentable {
    let scale: CGFloat
    func makeNSView(context: Context) -> ChromeView { ChromeView() }
    func updateNSView(_ nsView: ChromeView, context: Context) {
        nsView.scale = scale
        nsView.apply()
    }
}

final class ChromeView: NSView {
    var scale: CGFloat = 1
    private weak var watchedContainer: NSView?
    private var applying = false
    private var pending = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        watchedContainer = nil
        guard let window else { return }
        // A rebuilt copy taking over stays invisible until it's ready.
        Handoff.prepare(window)
        for name in [
            NSWindow.didResizeNotification,
            NSWindow.didEndLiveResizeNotification,
            NSWindow.didExitFullScreenNotification,
            NSWindow.didBecomeKeyNotification,
            NSWindow.didResignKeyNotification,
            NSWindow.didBecomeMainNotification,
            NSWindow.didChangeScreenNotification,
            NSWindow.didDeminiaturizeNotification,
        ] {
            NotificationCenter.default.addObserver(self, selector: #selector(changed), name: name, object: window)
        }
        apply()
        // The first layout pass can run after this; settle once more.
        DispatchQueue.main.async { [weak self] in self?.apply() }
    }

    /// Switching light and dark makes AppKit lay the title bar out again.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        scheduleApply()
    }

    @objc private func changed(_ note: Notification) { scheduleApply() }

    /// AppKit resets the title bar to its own height on many events,
    /// including some with no notification. Re-applying on the next turn of
    /// the run loop lets its layout finish first, and coalesces bursts.
    private func scheduleApply() {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.async { [weak self] in
            self?.pending = false
            self?.apply()
        }
    }

    func apply() {
        guard !applying else { return }
        applying = true
        defer { applying = false }

        // Clear so the sidebar can be translucent; SwiftUI paints the colour.
        if let window, window.isOpaque {
            window.isOpaque = false
            window.backgroundColor = .clear
        }
        guard let window, !window.styleMask.contains(.fullScreen),
              let close = window.standardWindowButton(.closeButton),
              let titlebar = close.superview,
              let container = titlebar.superview
        else { return }

        // Watch the title bar itself: when AppKit shrinks it back, put it back.
        if watchedContainer !== container {
            watchedContainer = container
            for view in [container, titlebar] {
                view.postsFrameChangedNotifications = true
                NotificationCenter.default.addObserver(self, selector: #selector(changed), name: NSView.frameDidChangeNotification, object: view)
            }
        }

        let height = Chrome.lightsCenterY * 2 * scale
        var frame = container.frame
        frame.size.height = height
        frame.origin.y = window.frame.height - height
        if container.frame != frame { container.frame = frame }
        if titlebar.frame != container.bounds { titlebar.frame = container.bounds }

        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        for (index, type) in buttons.enumerated() {
            guard let button = window.standardWindowButton(type) else { continue }
            let origin = NSPoint(x: Chrome.lightsLeading + CGFloat(index) * 20, y: (height - button.frame.height) / 2)
            if button.frame.origin != origin { button.setFrameOrigin(origin) }
        }
    }
}
