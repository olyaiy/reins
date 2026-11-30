import AppKit
import Foundation
import Security
import SwiftUI
import PiKit
@testable import ReinsCore

/// The provider's logo, drawn in the current foreground colour; a letter
/// when no logo is bundled.
struct ProviderLogo: View {
    let provider: String
    var size: CGFloat = 16

    @MainActor private static var cache: [String: NSImage] = [:]

    var body: some View {
        if let image = Self.image(for: provider) {
            Image(nsImage: image)
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            Text(String(Provider.named(provider).name.prefix(1)))
                .font(.system(size: size * 0.7, weight: .semibold, design: .rounded))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }

    @MainActor static func image(for provider: String) -> NSImage? {
        let key = provider.hasPrefix("openai") ? "openai" : provider
        if let cached = cache[key] { return cached }
        guard let svg = ProviderLogoData.svg[key], let image = NSImage(data: Data(svg.utf8)) else { return nil }
        image.isTemplate = true
        cache[key] = image
        return image
    }
}
