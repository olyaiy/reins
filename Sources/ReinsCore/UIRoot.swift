import SwiftUI

/// A way to build the window's content. The app starts with the UI it was
/// built with; the live reloader swaps in versions from rebuilt copies.
final class UIRoot: @unchecked Sendable {
    let make: () -> AnyView
    init(make: @escaping () -> AnyView) { self.make = make }
}
