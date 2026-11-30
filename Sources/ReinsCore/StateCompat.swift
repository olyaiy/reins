import SwiftUI

/// In the macOS 27 SDK `@State` resolves to a macro whose compiler plugin
/// ships only with Xcode. This alias names the property wrapper directly, so
/// the app also builds with just the Command Line Tools.
typealias ViewState<Value> = SwiftUI.State<Value>
