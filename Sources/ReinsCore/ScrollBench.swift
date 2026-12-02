import AppKit
import QuartzCore

/// Measures how smoothly the open chat scrolls.
///
/// Scrolls the transcript from the bottom to the top and back in steps of a
/// brisk flick, and times the work each step costs: laying out and drawing
/// the rows that come into view. Work longer than the display's refresh
/// interval is a dropped frame, a visible stutter. It times the work
/// itself, so it measures the same whether or not the window is in front.
/// Results go to ~/Library/Application Support/Reins/scroll-bench.txt.
@MainActor
final class ScrollBench: NSObject {
    static let shared = ScrollBench()

    private var scrollView: NSScrollView?
    private var link: Timer?
    private var frames: [Double] = []
    private var direction: CGFloat = -1
    private var passes = 0
    private var label = ""
    private var completion: ((String) -> Void)?
    /// Points per frame: a brisk flick.
    private let step: CGFloat = 45

    /// Lets a script start a measurement without clicking:
    /// post `app.reins.measure-scrolling` with a session file path (or empty
    /// for the open chat) and a label after "|".
    func listen(model: AppModel) {
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("app.reins.measure-scrolling"), object: nil, queue: .main
        ) { [weak model] note in
            let parts = (note.object as? String ?? "").components(separatedBy: "|")
            MainActor.assumeIsolated {
                guard let model else { return self.note("no app model") }
                let path = parts.first ?? ""
                if !path.isEmpty {
                    if let chat = model.chats.first(where: { $0.sessionFile == path }) {
                        model.route = .chat(chat.id)
                    } else if let saved = SavedSessions.session(at: path) {
                        model.open(saved)
                    }
                }
                let label = parts.count > 1 ? parts[1] : ""
                // Give the chat a moment to load, then time switching to it
                // from another page and back, then scroll it.
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    self.measureOpen(model: model, label: label)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.run(label: label) }
                }
            }
        }
    }

    /// Times showing the open chat after another page: building and laying
    /// out its transcript and drawing it.
    func measureOpen(model: AppModel, label: String) {
        guard case .chat(let id) = model.route,
              let window = NSApp.windows.first(where: { $0.contentView != nil && $0.frame.width >= 600 && !($0 is NSPanel) })
        else { return }
        var times: [Double] = []
        for _ in 0..<3 {
            model.route = .settings
            window.layoutIfNeeded(); window.displayIfNeeded()
            let started = CACurrentMediaTime()
            model.route = .chat(id)
            window.layoutIfNeeded(); window.displayIfNeeded()
            times.append((CACurrentMediaTime() - started) * 1000)
        }
        let messages = model.chats.first { $0.id == id }?.messages.count ?? 0
        record(String(format: "%@ %@ · open %d messages · %.1f / %.1f / %.1f ms",
                      ISO8601DateFormatter().string(from: Date()) as NSString, label as NSString, messages, times[0], times[1], times[2]))
    }

    private func record(_ line: String) {
        let file = Self.resultsFile
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let existing = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (existing + line + "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    static var resultsFile: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Reins/scroll-bench.txt")
    }

    func run(label: String = "", completion: ((String) -> Void)? = nil) {
        guard link == nil else { return note("already running") }
        guard let window = NSApp.windows.first(where: { $0.contentView != nil && $0.frame.width >= 600 && !($0 is NSPanel) })
        else { return note("no chat window (windows: \(NSApp.windows.map { "\(type(of: $0)) \(Int($0.frame.width))" }))") }
        guard let content = window.contentView, let scroll = Self.tallestScrollView(in: content)
        else { return note("no scroll view in the window") }
        scrollView = scroll
        self.label = label
        self.completion = completion
        frames = []
        passes = 0
        direction = -1
        // Start at the bottom, like an open chat.
        let maxY = max(0, (scroll.documentView?.frame.height ?? 0) - scroll.contentView.bounds.height)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: scroll.documentView?.isFlipped == true ? maxY : 0))
        scroll.reflectScrolledClipView(scroll.contentView)
        let link = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in MainActor.assumeIsolated { self.tick() } }
        RunLoop.main.add(link, forMode: .common)
        self.link = link
    }

    private func tick() {
        guard let scroll = scrollView, let document = scroll.documentView else { return finish() }
        let started = CACurrentMediaTime()
        defer {
            // Lay out and draw now, so the step's whole cost is counted.
            scroll.window?.layoutIfNeeded()
            scroll.window?.displayIfNeeded()
            frames.append((CACurrentMediaTime() - started) * 1000)
        }
        let flipped = document.isFlipped
        let maxY = max(0, document.frame.height - scroll.contentView.bounds.height)
        var y = scroll.contentView.bounds.origin.y
        // Upward first (towards older messages), then back down.
        let up: CGFloat = flipped ? -1 : 1
        y += step * (direction < 0 ? up : -up)
        let atTop = flipped ? y <= 0 : y >= maxY
        let atBottom = flipped ? y >= maxY : y <= 0
        y = min(max(y, 0), maxY)
        scroll.contentView.scroll(to: NSPoint(x: scroll.contentView.bounds.origin.x, y: y))
        scroll.reflectScrolledClipView(scroll.contentView)
        if (direction < 0 && atTop) || (direction > 0 && atBottom) {
            direction = -direction
            passes += 1
            if passes >= 2 { finish() }
        }
    }

    /// Records why a measurement couldn't run.
    private func note(_ reason: String) {
        let file = Self.resultsFile
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let existing = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (existing + "not measured: " + reason + "\n").write(to: file, atomically: true, encoding: .utf8)
        completion?(reason)
        completion = nil
    }

    private func finish() {
        link?.invalidate()
        link = nil
        let refresh = 1000 / Double(max(NSScreen.main?.maximumFramesPerSecond ?? 60, 1))
        let sorted = frames.sorted()
        func percentile(_ p: Double) -> Double { sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * p))] }
        let average = frames.isEmpty ? 0 : frames.reduce(0, +) / Double(frames.count)
        let dropped = frames.filter { $0 > refresh }.count
        let height = Int(scrollView?.documentView?.frame.height ?? 0)
        let report = String(
            format: "%@ %@ · %d steps over %dpt · budget %.2f ms · work avg %.2f ms · p95 %.2f ms · p99 %.2f ms · worst %.2f ms · over budget %d (%.1f%%)",
            ISO8601DateFormatter().string(from: Date()) as NSString, label as NSString, frames.count, height, refresh,
            average, percentile(0.95), percentile(0.99), sorted.last ?? 0, dropped,
            frames.isEmpty ? 0 : Double(dropped) / Double(frames.count) * 100
        )
        let file = Self.resultsFile
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let existing = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (existing + report + "\n").write(to: file, atomically: true, encoding: .utf8)
        scrollView = nil
        completion?(report)
        completion = nil
    }

    /// The transcript: the scroll view with the most content.
    private static func tallestScrollView(in view: NSView) -> NSScrollView? {
        var best: NSScrollView?
        var bestHeight: CGFloat = 0
        func walk(_ view: NSView) {
            if let scroll = view as? NSScrollView, let height = scroll.documentView?.frame.height,
               height > bestHeight, scroll.frame.width > 300 {
                best = scroll
                bestHeight = height
            }
            view.subviews.forEach(walk)
        }
        walk(view)
        return best
    }
}
