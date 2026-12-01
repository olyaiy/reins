import AppKit
import ObjectiveC

/// Thin scroll bars that show only while scrolling, everywhere in Reins.
///
/// With "Show scroll bars: Always" in System Settings, or a mouse plugged
/// in, macOS gives every list a thick, always-on bar with a track. Reins is
/// built around quiet surfaces, so it always uses the overlay style instead.
/// Every scroll view asks NSScroller which style to use; answering "overlay"
/// covers SwiftUI's scroll views too, which can't be styled one by one.
public enum OverlayScrollers {
    @MainActor private static var installed = false

    @MainActor public static func install() {
        guard !installed else { return }
        installed = true
        let selector = #selector(getter: NSScroller.preferredScrollerStyle)
        guard let method = class_getClassMethod(NSScroller.self, selector) else { return }
        let overlay: @convention(block) (AnyObject) -> Int = { _ in NSScroller.Style.overlay.rawValue }
        method_setImplementation(method, imp_implementationWithBlock(overlay))
        // Scroll views already on screen pick up the new style.
        NotificationCenter.default.post(name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
    }
}
