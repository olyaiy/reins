import AppKit
import Foundation

/// Swapping in a rebuilt Reins without the person seeing it quit.
///
/// The running copy builds the new one in the background, then launches it
/// hidden with a token. The new copy restores the same chats and page, puts
/// its window exactly where the old one was, waits until the open chat has
/// loaded, then shows itself and posts the token. The old copy quits the
/// moment it hears it. Two identical windows in the same place, swapped in
/// one frame.
@MainActor
enum Handoff {
    static let notification = Notification.Name("app.reins.handoff.ready")
    private static let environmentKey = "REINS_HANDOFF"

    /// Set in the new copy while it's taking over.
    private(set) static var incoming: (token: String, frame: NSRect?, activate: Bool, windowNumber: Int?, hidden: Bool)?
    private static weak var model: AppModel?

    // MARK: New copy

    /// Called when the restored state is read, before any window exists.
    static func receive(frame: NSRect?, activate: Bool, windowNumber: Int? = nil, hidden: Bool = false, model: AppModel) {
        self.model = model
        guard let token = ProcessInfo.processInfo.environment[environmentKey] else {
            // An ordinary launch: only the window's place carries over.
            launchFrame = frame
            return
        }
        incoming = (token, frame, activate, windowNumber, hidden)
    }

    /// Called when the window appears: keep it invisible in the old one's
    /// place until it has something to show.
    static func prepare(_ window: NSWindow) {
        guard let incoming else {
            restoreFrame(window)
            return
        }
        window.alphaValue = 0
        // Opening the window can make Reins the active app; if it wasn't
        // before the restart, give focus straight back to what was.
        if !incoming.activate, NSApp.isActive { NSApp.deactivate() }
        if let frame = incoming.frame { window.setFrame(frame, display: false) }
        Task { @MainActor in
            await waitUntilLoaded()
            window.alphaValue = 1
            if incoming.hidden {
                // Hidden before the restart: stay hidden.
                NSApp.hide(nil)
            } else if incoming.activate {
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
            } else if let old = incoming.windowNumber {
                // Reins wasn't in front: take the old window's exact place in
                // the stack, so whatever you were working in stays on top.
                window.order(.above, relativeTo: old)
            } else {
                window.orderBack(nil)
            }
            DistributedNotificationCenter.default().postNotificationName(
                notification, object: incoming.token, userInfo: nil, deliverImmediately: true
            )
            Self.incoming = nil
        }
    }

    /// Where the window was when Reins last quit, for an ordinary launch.
    private static var launchFrame: NSRect?

    /// Puts the first window back where it was, if that's still on a screen
    /// (a display may have been unplugged since).
    private static func restoreFrame(_ window: NSWindow) {
        guard let frame = launchFrame else { return }
        launchFrame = nil
        let visible = NSScreen.screens.contains { $0.visibleFrame.intersection(frame).width >= 200 }
        if visible, frame.width >= 600, frame.height >= 400 { window.setFrame(frame, display: false) }
        // The reopened chat's transcript is read from its file in the
        // background, a few milliseconds for even a long chat. Show the
        // window when it's in, rather than an empty chat a frame before.
        guard let model, case .chat(let id) = model.route,
              let chat = model.chats.first(where: { $0.id == id }), chat.messages.isEmpty, !chat.isUntouched
        else { return }
        window.alphaValue = 0
        Task { @MainActor in
            await waitUntilLoaded(within: 0.5)
            window.alphaValue = 1
        }
    }

    /// The open chat's history comes from Pi a moment after launch; showing
    /// the window before then would flash an empty transcript.
    private static func waitUntilLoaded(within limit: TimeInterval = 3) async {
        let deadline = Date().addingTimeInterval(limit)
        if limit >= 3 { try? await Task.sleep(for: .milliseconds(120)) }
        while Date() < deadline {
            guard let model, case .chat(let id) = model.route,
                  let chat = model.chats.first(where: { $0.id == id })
            else { return }
            if !chat.messages.isEmpty || chat.isUntouched { return }
            try? await Task.sleep(for: .milliseconds(limit >= 3 ? 40 : 8))
        }
    }

    // MARK: Old copy

    enum Outcome { case tookOver, busy, failed }

    /// Launches the new build hidden and quits once it has taken over. The
    /// swap takes a few seconds; if something starts in the meantime (a
    /// message sent, a sign-in), the new copy is closed instead, so nothing
    /// running is ever cut off, and the caller tries again later.
    static func launch(_ app: URL, stillIdle: @escaping @MainActor () -> Bool) async -> Outcome {
        let waiter = HandoffWaiter()
        guard await waiter.launch(app, environmentKey: environmentKey) else {
            // Never leave a half-started copy running in the background.
            waiter.newCopy?.terminate()
            return .failed
        }
        guard stillIdle() else {
            waiter.newCopy?.terminate()
            return .busy
        }
        NSApp.terminate(nil)
        return .tookOver
    }
}

/// Waits for the new copy's "ready" signal, or gives up after a while.
@MainActor
final class HandoffWaiter {
    private var continuation: CheckedContinuation<Bool, Never>?
    private var observer: NSObjectProtocol?
    /// The copy that was launched, so it can be closed if it can't take over.
    private(set) var newCopy: NSRunningApplication?

    func launch(_ app: URL, environmentKey: String) async -> Bool {
        let token = UUID().uuidString
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        configuration.environment = [environmentKey: token]
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            observer = DistributedNotificationCenter.default().addObserver(
                forName: Handoff.notification, object: token, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.finish(true) }
            }
            NSWorkspace.shared.openApplication(at: app, configuration: configuration) { [weak self] running, error in
                Task { @MainActor in
                    self?.newCopy = running
                    if error != nil { self?.finish(false) }
                }
            }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(20))
                self?.finish(false)
            }
        }
    }

    private func finish(_ ok: Bool) {
        guard let continuation else { return }
        self.continuation = nil
        if let observer { DistributedNotificationCenter.default().removeObserver(observer) }
        continuation.resume(returning: ok)
    }
}
