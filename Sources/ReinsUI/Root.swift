import PiKit
import SwiftUI
@testable import ReinsCore

/// The whole window's content. The app shows this, and a hot-reloaded copy
/// of this module hands over its own version through `reins_ui_root`.
public func makeRootView() -> AnyView {
    AnyView(ContentView())
}

/// Entry point the live reloader looks up in a freshly built copy of the UI.
@_cdecl("reins_ui_root")
public func reinsUIRoot() -> UnsafeMutableRawPointer {
    Unmanaged.passRetained(UIRoot(make: makeRootView)).toOpaque()
}
