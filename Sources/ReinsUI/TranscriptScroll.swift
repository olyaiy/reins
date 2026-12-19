import AppKit
import PiKit
import QuartzCore
import SwiftUI

private enum HoldTranscriptKey: EnvironmentKey {
    static let defaultValue: @MainActor () -> Void = {}
}

extension EnvironmentValues {
    var holdTranscript: @MainActor () -> Void {
        get { self[HoldTranscriptKey.self] }
        set { self[HoldTranscriptKey.self] = newValue }
    }
}

/// A native scroll view around SwiftUI content.
///
/// SwiftUI's ScrollView redraws its content for every scroll offset; an
/// AppKit scroll view just moves the layers already drawn, so scrolling
/// costs next to nothing however long the chat is. It also gives exact
/// control over the two things a chat needs:
/// - stay pinned to the bottom while a reply streams in, unless you've
///   scrolled up to read;
/// - when earlier messages are added above, keep what you were looking at
///   where it was.
@MainActor @Observable
final class ReadingIntent {
    var held = false
    @ObservationIgnored var resume: (() -> Void)?
    @ObservationIgnored var streaming = false
    @ObservationIgnored private var dwell: Task<Void, Never>?
    @ObservationIgnored private var point = NSEvent.mouseLocation

    func cancel() {
        dwell?.cancel()
        dwell = nil
        point = NSEvent.mouseLocation
    }

    func overText() {
        guard streaming, !held, point != NSEvent.mouseLocation else { return }
        cancel()
        dwell = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, let self, self.streaming,
                  self.point == NSEvent.mouseLocation, NSApp.isActive else { return }
            self.held = true
        }
    }
}

final class ReplyScrollView: NSScrollView {
    var wheel: ((CGFloat) -> Void)?
    override func scrollWheel(with event: NSEvent) {
        wheel?(event.scrollingDeltaY)
        super.scrollWheel(with: event)
    }
}

/// Where each laid-out row of a transcript starts, by message position, in
/// the transcript's own coordinates. Written as rows lay out (not as you
/// scroll, which moves layers SwiftUI never hears about) and read only when
/// a reading place is saved or put back, so nothing redraws for it.
@MainActor
final class RowTops {
    var tops: [Int: CGFloat] = [:]

    /// The row at or above a point: the one a reading place is measured from.
    func row(atOrAbove y: CGFloat) -> (index: Int, top: CGFloat)? {
        var best: (index: Int, top: CGFloat)?
        for (index, top) in tops where top <= y + 0.5 {
            if best == nil || top > best!.top || (top == best!.top && index > best!.index) { best = (index, top) }
        }
        return best
    }

    /// The row for a message, or the nearest laid out before it (one folded
    /// away into its turn's summary, say).
    func row(atOrBefore message: Int) -> (index: Int, top: CGFloat)? {
        tops.filter { $0.key <= message }.max { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
}

/// Reports where a row starts into `RowTops`.
struct RowTop: ViewModifier {
    static let space = "transcript"
    let index: Int?
    let tops: RowTops

    func body(content: Content) -> some View {
        if let index {
            content
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).minY } action: { tops.tops[index] = $0 }
                .onDisappear { tops.tops[index] = nil }
        } else {
            content
        }
    }
}

struct TranscriptScroll<Content: View>: NSViewRepresentable {
    /// Changes whenever the content does, so it's re-hosted.
    let version: Int
    /// Called when you scroll near the top, to load earlier messages.
    var nearTop: (@MainActor () -> Void)?
    /// Set just before content is added above what's on screen.
    var growingAbove: Bool
    let reading: ReadingIntent
    let streaming: Bool
    var rowTops = RowTops()
    /// Where to open instead of the bottom.
    var restore: ReadingPosition?
    /// The place has been put back.
    var restored: @MainActor () -> Void = {}
    /// Where you're reading now (nil at the bottom), once scrolling settles.
    var placeChanged: @MainActor (ReadingPosition?) -> Void = { _ in }
    @ViewBuilder var content: () -> Content

    @MainActor
    final class Coordinator: NSObject {
        var controller: NSHostingController<TranscriptRoot<Content>>?
        var host: NSView? { controller?.view }
        var height: NSLayoutConstraint?
        var measuredWidth: CGFloat = 0

        /// Sizes the content for the real column width. SwiftUI's own
        /// "ideal size" can come out shorter than the content really is,
        /// and a frame that's too short makes SwiftUI squeeze rows together.
        func fitHeight() {
            guard let controller, let scroll, let height else { return }
            let width = scroll.contentView.bounds.width
            guard width > 0 else { return }
            measuredWidth = width
            // A short chat sits at the bottom, just above the composer.
            let viewHeight = scroll.contentView.bounds.height
            if abs(controller.rootView.minHeight - viewHeight) > 0.5 {
                controller.rootView = TranscriptRoot(minHeight: viewHeight, content: controller.rootView.content,
                                                     hold: controller.rootView.hold,
                                                     heightChanged: controller.rootView.heightChanged)
            }
            let fitted = controller.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
            if abs(height.constant - fitted) > 0.5 { height.constant = ceil(fitted) }
        }

        /// The content says how tall it now is: size the scroll range to match,
        /// so nothing ends up above the top where it can't be reached.
        func contentHeightChanged(_ contentHeight: CGFloat) {
            guard let scroll, let height else { return }
            let target = ceil(max(contentHeight, scroll.contentView.bounds.height))
            if abs(height.constant - target) > 0.5 { height.constant = target }
        }

        @objc func clipFrameChanged(_ note: Notification) {
            guard let scroll else { return }
            let size = scroll.contentView.bounds.size
            guard abs(size.width - measuredWidth) > 0.5 || abs(size.height - (controller?.rootView.minHeight ?? 0)) > 0.5 else { return }
            fitHeight()
        }
        weak var scroll: NSScrollView?
        var pinnedToBottom = true
        weak var reading: ReadingIntent?
        var dragMonitor: Any?
        var link: CADisplayLink?
        var direction: CGFloat = 0
        var reachedBottom = false
        var startY: CGFloat = 0

        var rowTops = RowTops()
        var restore: ReadingPosition?
        var restored: @MainActor () -> Void = {}
        var placeChanged: @MainActor (ReadingPosition?) -> Void = { _ in }
        /// Putting a reading place back: nothing is reported until it's done.
        var restoring = false
        var lastPlace: ReadingPosition??
        var placeCheck: DispatchWorkItem?

        /// Opens at the saved place. Rows report where they start as they
        /// lay out, which can trail the first frame, so it tries again each
        /// frame for up to a second before settling for the bottom, keeping
        /// the saved place for next time.
        func applyRestore(_ place: ReadingPosition, attempts: Int = 60) {
            guard let scroll, let document = scroll.documentView else { return }
            let exact = rowTops.tops[place.message]
            guard let row = exact.map({ (place.message, $0) }) ?? (attempts < 50 ? rowTops.row(atOrBefore: place.message) : nil) else {
                if attempts > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.016) { [weak self] in
                        self?.applyRestore(place, attempts: attempts - 1)
                    }
                } else {
                    finishRestore(atBottom: true, forget: false)
                }
                return
            }
            let bottom = max(0, document.frame.height - scroll.contentView.bounds.height)
            let y = min(max(0, row.1 + (row.0 == place.message ? place.offset : 0)), bottom)
            if y >= bottom - 2 {
                finishRestore(atBottom: true)
                return
            }
            pinnedToBottom = false
            reading?.held = true
            scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
            scroll.reflectScrolledClipView(scroll.contentView)
            lastPlace = .some(place)
            finishRestore(atBottom: false)
        }

        /// `forget`: the place turned out to be the bottom anyway.
        private func finishRestore(atBottom: Bool, forget: Bool = true) {
            restoring = false
            if atBottom, let scroll {
                pinnedToBottom = true
                scrollToBottom(scroll)
                // Either way, being at the bottom isn't reported again; only
                // when the bottom is the real place is the saved one dropped.
                lastPlace = .some(nil)
                if forget { placeChanged(nil) }
            }
            restored()
        }

        /// The place you're reading: the row at the top of the view and how
        /// far into it. Nil when at the bottom.
        func currentPlace() -> ReadingPosition? {
            guard let scroll, let document = scroll.documentView else { return nil }
            let clip = scroll.contentView.bounds
            if clip.maxY >= document.frame.height - 12 { return nil }
            // Moved off the bottom by something other than the wheel or a
            // drag (the scroll bar's keys, accessibility): you're reading.
            if pinnedToBottom {
                guard link == nil else { return nil }
                pinnedToBottom = false
                reading?.held = true
            }
            guard let row = rowTops.row(atOrAbove: clip.minY) else { return nil }
            return ReadingPosition(message: row.index, offset: Double(clip.minY - row.top))
        }

        /// Reports the place once scrolling has been still for a moment.
        /// Scrolling only reschedules a check; it never measures.
        func placeMayHaveChanged() {
            // Gliding to the latest: nothing to check until it gets there.
            guard !restoring, link == nil else { return }
            placeCheck?.cancel()
            let check = DispatchWorkItem { [weak self] in
                guard let self, !self.restoring, !self.liveScrolling else { return }
                let place = self.currentPlace()
                if self.lastPlace != .some(place) {
                    self.lastPlace = .some(place)
                    self.placeChanged(place)
                }
            }
            placeCheck = check
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: check)
        }

        func hold() {
            reachedBottom = false
            reading?.cancel()
            reading?.held = true
            pinnedToBottom = false
            stopGlide()
        }

        func follow() {
            reading?.cancel()
            reading?.held = false
            pinnedToBottom = true
            if !restoring, lastPlace != .some(nil) {
                lastPlace = .some(nil)
                placeChanged(nil)
            }
            glideToBottom()
        }
        var nearTop: (@MainActor () -> Void)?
        var growingAbove = false
        var lastHeight: CGFloat = 0
        var didFirstLayout = false
        var askedForEarlier = false
        /// You're scrolling (a flick's momentum included). Any scroll the
        /// view makes itself now would cut it dead, so it makes none.
        var liveScrolling = false
        /// Reached the top mid-scroll: load earlier messages once it ends.
        var earlierWanted = false

        @objc func liveScrollStarted(_ note: Notification) {
            startY = scroll?.contentView.bounds.minY ?? 0
            reading?.cancel()
            stopGlide()
            liveScrolling = true
            ChatScrolling.live = true
            if let scroll { LiveScrollMeter.shared.start(on: scroll) }
        }

        @objc func liveScrollEnded(_ note: Notification) {
            liveScrolling = false
            ChatScrolling.live = false
            LiveScrollMeter.shared.stop()
            ChatScrolling.lastMoved = CACurrentMediaTime()
            guard let scroll, let document = scroll.documentView else { return }
            let clip = scroll.contentView.bounds
            if reachedBottom || (clip.maxY >= document.frame.height - 12 && (direction < 0 || clip.minY > startY)) {
                follow()
            } else if clip.minY < startY || clip.maxY < document.frame.height - 12 {
                hold()
            } else if pinnedToBottom {
                glideToBottom()
            }
            direction = 0
            reachedBottom = false
            placeMayHaveChanged()
            if earlierWanted, clip.minY < 400 {
                earlierWanted = false
                askedForEarlier = true
                DispatchQueue.main.async { [weak self] in self?.nearTop?() }
            }
        }

        @objc func boundsChanged(_ note: Notification) {
            guard let scroll, let document = scroll.documentView else { return }
            let clip = scroll.contentView.bounds
            if liveScrolling && clip.minY < startY && pinnedToBottom { hold() }
            if direction < 0 && clip.maxY >= document.frame.height - 2 {
                if liveScrolling { reachedBottom = true }
                else {
                    direction = 0
                    follow()
                }
            }
            if liveScrolling { ChatScrolling.lastMoved = CACurrentMediaTime() }
            placeMayHaveChanged()
            if clip.minY < 400 {
                if !askedForEarlier, nearTop != nil {
                    if liveScrolling {
                        earlierWanted = true
                    } else {
                        askedForEarlier = true
                        DispatchQueue.main.async { [weak self] in self?.nearTop?() }
                    }
                }
            } else {
                askedForEarlier = false
                earlierWanted = false
            }
        }

        @objc func frameChanged(_ note: Notification) {
            guard let scroll, let document = scroll.documentView else { return }
            let height = document.frame.height
            defer { lastHeight = height }
            let clip = scroll.contentView
            if !didFirstLayout {
                guard height > 0 else { return }
                didFirstLayout = true
                if let restore {
                    restoring = true
                    pinnedToBottom = false
                    DispatchQueue.main.async { [weak self] in self?.applyRestore(restore) }
                } else {
                    scrollToBottom(scroll)
                }
                return
            }
            let grew = height - lastHeight
            if growingAbove, grew != 0 {
                // Earlier messages came in above: keep the view where it was.
                growingAbove = false
                askedForEarlier = false
                clip.scroll(to: NSPoint(x: 0, y: clip.bounds.minY + grew))
                scroll.reflectScrolledClipView(clip)
            } else if pinnedToBottom, !liveScrolling {
                glideToBottom()
            }
        }

        // One display clock follows the latest measured height, even during bursts.
        func glideToBottom() {
            guard link == nil, let scroll, !liveScrolling, pinnedToBottom,
                  reading?.held != true else { return }
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                scrollToBottom(scroll)
                return
            }
            let clock = scroll.displayLink(target: self, selector: #selector(step(_:)))
            link = clock
            clock.add(to: .main, forMode: .common)
        }

        func stopGlide() {
            link?.invalidate()
            link = nil
        }

        @objc func step(_ clock: CADisplayLink) {
            guard let scroll, let document = scroll.documentView, !liveScrolling,
                  pinnedToBottom, reading?.held != true else { stopGlide(); return }
            let clip = scroll.contentView
            let target = max(0, document.frame.height - clip.bounds.height)
            let gap = target - clip.bounds.minY
            if gap <= 1 || gap > 900 {
                stopGlide()
                scrollToBottom(scroll)
                return
            }
            let dt = max(0.001, clock.targetTimestamp - clock.timestamp)
            let distance = max(1, gap * (1 - exp(-dt * 15)))
            clip.scroll(to: NSPoint(x: 0, y: clip.bounds.minY + distance))
            scroll.reflectScrolledClipView(clip)
        }

        func scrollToBottom(_ scroll: NSScrollView) {
            guard !liveScrolling, let document = scroll.documentView else { return }
            let y = max(0, document.frame.height - scroll.contentView.bounds.height)
            scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = ReplyScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.contentView.drawsBackground = false
        scroll.contentView.postsBoundsChangedNotifications = true

        // Hosting views are top-down, so content starts at the top.
        let coordinator = context.coordinator
        coordinator.reading = reading
        reading.resume = { [weak coordinator] in coordinator?.follow() }
        scroll.wheel = { [weak coordinator] dy in
            guard let coordinator, dy != 0 else { return }
            coordinator.direction = dy
            if dy > 0 { coordinator.hold() }
            else if let view = coordinator.scroll, let doc = view.documentView,
                    view.contentView.bounds.maxY >= doc.frame.height - 2 { coordinator.follow() }
        }
        coordinator.dragMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseDown]) { [weak coordinator] event in
            if let coordinator, let view = coordinator.scroll, event.window === view.window,
               coordinator.reading?.streaming == true,
               event.type == .leftMouseDragged || event.clickCount >= 2,
               view.bounds.contains(view.convert(event.locationInWindow, from: nil)),
               !coordinator.liveScrolling, coordinator.pinnedToBottom {
                coordinator.hold()
            }
            return event
        }
        let controller = NSHostingController(rootView: TranscriptRoot(minHeight: 0, content: content(), hold: { [weak coordinator] in
            // Keep the clip origin through the disclosure layout, then resume
            // following only if the reader is still at the bottom.
            coordinator?.pinnedToBottom = false
            DispatchQueue.main.async { [weak coordinator] in
                guard let coordinator, let scroll = coordinator.scroll, let doc = scroll.documentView else { return }
                scroll.layoutSubtreeIfNeeded()
                coordinator.pinnedToBottom = scroll.contentView.bounds.maxY >= doc.frame.height - 24
            }
        }) { [weak coordinator] in
            coordinator?.contentHeightChanged($0)
        })
        controller.sizingOptions = []
        let host = controller.view
        host.translatesAutoresizingMaskIntoConstraints = false
        host.postsFrameChangedNotifications = true
        scroll.documentView = host
        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
            host.topAnchor.constraint(equalTo: clip.topAnchor),
        ])
        let height = host.heightAnchor.constraint(equalToConstant: 1)
        height.isActive = true
        clip.postsFrameChangedNotifications = true

        coordinator.controller = controller
        coordinator.rowTops = rowTops
        coordinator.restore = restore
        coordinator.restored = restored
        coordinator.placeChanged = placeChanged
        coordinator.scroll = scroll
        coordinator.height = height
        coordinator.nearTop = nearTop
        FlickReplay.scroll = scroll
        FlickReplay.listen()
        NotificationCenter.default.addObserver(coordinator, selector: #selector(Coordinator.boundsChanged(_:)),
                                               name: NSView.boundsDidChangeNotification, object: clip)
        NotificationCenter.default.addObserver(coordinator, selector: #selector(Coordinator.frameChanged(_:)),
                                               name: NSView.frameDidChangeNotification, object: host)
        NotificationCenter.default.addObserver(coordinator, selector: #selector(Coordinator.clipFrameChanged(_:)),
                                               name: NSView.frameDidChangeNotification, object: clip)
        NotificationCenter.default.addObserver(coordinator, selector: #selector(Coordinator.liveScrollStarted(_:)),
                                               name: NSScrollView.willStartLiveScrollNotification, object: scroll)
        NotificationCenter.default.addObserver(coordinator, selector: #selector(Coordinator.liveScrollEnded(_:)),
                                               name: NSScrollView.didEndLiveScrollNotification, object: scroll)
        DispatchQueue.main.async { coordinator.fitHeight() }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.nearTop = nearTop
        coordinator.restored = restored
        coordinator.placeChanged = placeChanged
        if growingAbove { coordinator.growingAbove = true }
        reading.streaming = streaming
        if let controller = coordinator.controller {
            controller.rootView = TranscriptRoot(minHeight: controller.rootView.minHeight, content: content(),
                                                 hold: controller.rootView.hold,
                                                 heightChanged: controller.rootView.heightChanged)
        }
        coordinator.fitHeight()
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(coordinator)
        coordinator.placeCheck?.cancel()
        coordinator.stopGlide()
        coordinator.reading?.cancel()
        if let monitor = coordinator.dragMonitor { NSEvent.removeMonitor(monitor) }
    }
}


/// The hosted content, at least as tall as the view and aligned to its
/// bottom, so a short chat sits just above the composer.
struct TranscriptRoot<Content: View>: View {
    var minHeight: CGFloat
    var content: Content
    var hold: @MainActor () -> Void = {}
    /// The content's natural height, whenever it changes for any reason:
    /// a new message, or something opened inside a row.
    var heightChanged: (CGFloat) -> Void = { _ in }

    var body: some View {
        content
            .environment(\.holdTranscript, hold)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heightChanged($0) }
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottom)
    }
}
