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

/// Times the frames of real scrolls, trackpad and all: each scroll's
/// dropped frames go to ~/Library/Application Support/Reins/scroll-live.txt.
@MainActor final class LiveScrollMeter: NSObject {
    static let shared = LiveScrollMeter()
    private var link: CADisplayLink?
    private var stamps: [CFTimeInterval] = []
    private var budget: CFTimeInterval = 1.0 / 120

    func start(on view: NSView) {
        stop(write: false)
        stamps = []
        budget = 1.0 / Double(view.window?.screen?.maximumFramesPerSecond ?? 120)
        let link = view.displayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) { stamps.append(link.timestamp) }

    func stop(write: Bool = true) {
        link?.invalidate()
        link = nil
        guard write, stamps.count > 4 else { return }
        let gaps = zip(stamps.dropFirst(), stamps).map { ($0 - $1) * 1000 }
        let slow = gaps.filter { $0 > budget * 1000 * 1.5 }
        let line = String(format: "%@ · %d frames · budget %.1f ms · dropped %d (%.1f%%) · worst gap %.1f ms\n",
                          ISO8601DateFormatter().string(from: .now), gaps.count, budget * 1000, slow.count,
                          Double(slow.count) / Double(gaps.count) * 100, gaps.max() ?? 0)
        let url = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Reins/scroll-live.txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile(); handle.write(Data(line.utf8)); try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }
}

/// A test hook: `app.reins.flick` (object "up" or "down") replays trackpad
/// flicks into the open chat through NSScrollView's own scroll path, so
/// the frame meter can time them without anyone at the trackpad.
@MainActor enum FlickReplay {
    weak static var scroll: NSScrollView?
    private static var listening = false

    static func listen() {
        guard !listening else { return }
        listening = true
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("app.reins.flick"), object: nil, queue: .main) { note in
            let up = (note.object as? String) != "down"
            MainActor.assumeIsolated { run(up: up) }
        }
    }

    private static func event(_ dy: Int32, phase: Int64, momentum: Int64) -> NSEvent? {
        guard let cg = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: dy, wheel2: 0, wheel3: 0) else { return nil }
        cg.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        cg.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        cg.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
        cg.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: Int64(dy))
        return NSEvent(cgEvent: cg)
    }

    static func run(up: Bool) {
        guard let scroll else { return }
        let dir: Int32 = up ? 1 : -1
        var queue: [NSEvent] = []
        for _ in 0..<3 {
            queue += [event(0, phase: 128, momentum: 0), event(dir * 6, phase: 1, momentum: 0)].compactMap { $0 }
            for i in 0..<14 { if let e = event(dir * Int32(10 + i * 2), phase: 2, momentum: 0) { queue.append(e) } }
            if let e = event(0, phase: 4, momentum: 0) { queue.append(e) }
            var v = 40.0
            if let e = event(dir * 40, phase: 0, momentum: 1) { queue.append(e) }
            while v > 1 { v *= 0.96; if let e = event(dir * Int32(v), phase: 0, momentum: 2) { queue.append(e) } }
            if let e = event(0, phase: 0, momentum: 3) { queue.append(e) }
        }
        pending = queue
        // One event per frame, as a trackpad sends them.
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 120, repeats: true) { _ in
            MainActor.assumeIsolated { step() }
        }
    }

    private static var pending: [NSEvent] = []
    private static var timer: Timer?

    private static func step() {
        guard let scroll, !pending.isEmpty else { timer?.invalidate(); timer = nil; return }
        scroll.scrollWheel(with: pending.removeFirst())
    }
}
