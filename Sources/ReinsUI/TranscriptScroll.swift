import AppKit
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
struct TranscriptScroll<Content: View>: NSViewRepresentable {
    /// Changes whenever the content does, so it's re-hosted.
    let version: Int
    /// Called when you scroll near the top, to load earlier messages.
    var nearTop: (@MainActor () -> Void)?
    /// Set just before content is added above what's on screen.
    var growingAbove: Bool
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
        /// A glide to the bottom is under way; scrolling it causes doesn't
        /// count as you scrolling away.
        var gliding = false
        var glideScheduled = false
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
            pinnedToBottom = clip.maxY >= document.frame.height - 24
            if earlierWanted, clip.minY < 400 {
                earlierWanted = false
                askedForEarlier = true
                DispatchQueue.main.async { [weak self] in self?.nearTop?() }
            }
        }

        @objc func boundsChanged(_ note: Notification) {
            guard let scroll, let document = scroll.documentView else { return }
            let clip = scroll.contentView.bounds
            if !gliding { pinnedToBottom = clip.maxY >= document.frame.height - 24 }
            if liveScrolling { ChatScrolling.lastMoved = CACurrentMediaTime() }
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
                scrollToBottom(scroll)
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

        /// Follows new content with a short, smooth scroll instead of a jump,
        /// at most once per frame however many updates arrive.
        func glideToBottom() {
            guard !glideScheduled else { return }
            glideScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self, let scroll = self.scroll, let document = scroll.documentView else { return }
                self.glideScheduled = false
                guard self.pinnedToBottom, !self.liveScrolling else { return }
                let clip = scroll.contentView
                let target = max(0, document.frame.height - clip.bounds.height)
                let distance = target - clip.bounds.minY
                guard abs(distance) > 0.5 else { return }
                // A big jump (opening, a long paste) isn't worth animating.
                if abs(distance) > 900 { return self.scrollToBottom(scroll) }
                self.gliding = true
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.22
                    context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    context.allowsImplicitAnimation = true
                    clip.animator().setBoundsOrigin(NSPoint(x: 0, y: target))
                } completionHandler: { [weak self] in
                    MainActor.assumeIsolated {
                        self?.gliding = false
                        scroll.reflectScrolledClipView(clip)
                    }
                }
            }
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
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.contentView.drawsBackground = false
        scroll.contentView.postsBoundsChangedNotifications = true

        // Hosting views are top-down, so content starts at the top.
        let coordinator = context.coordinator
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
        if growingAbove { coordinator.growingAbove = true }
        if let controller = coordinator.controller {
            controller.rootView = TranscriptRoot(minHeight: controller.rootView.minHeight, content: content(),
                                                 hold: controller.rootView.hold,
                                                 heightChanged: controller.rootView.heightChanged)
        }
        coordinator.fitHeight()
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(coordinator)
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
