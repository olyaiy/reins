import SwiftUI

/// The "two wells" palette: a near-black window, two slightly lighter
/// rounded surfaces, and one warm yellow that only ever means "live".
enum Theme {
    static let window = Color(hex: 0x141413)
    static let well = Color(hex: 0x1D1C1B)
    static let raised = Color(hex: 0x282725)
    static let bubble = Color(hex: 0x2C2B29)
    static let chip = Color(hex: 0x33322F)
    static let popover = Color(hex: 0x232220)

    static let text = Color(hex: 0xECE9E3)
    static let body = Color(hex: 0xE4E0D9)
    static let nav = Color(hex: 0xDAD6CF)
    static let secondary = Color(hex: 0xA19D95)
    static let tertiary = Color(hex: 0x807C75)

    static let live = Color(hex: 0xE8C547)
    static let danger = Color(hex: 0xE59C8C)

    static let hover = Color.white.opacity(0.05)
    static let selected = Color.white.opacity(0.08)

    static let wellRadius: CGFloat = 14
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A round letter mark that identifies a model provider at a glance.
struct ProviderBadge: View {
    let provider: String
    var size: CGFloat = 16

    var body: some View {
        Text(String(Self.displayName(provider).prefix(1)))
            .font(.system(size: size * 0.56, weight: .bold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(Self.color(provider), in: .circle)
            .accessibilityHidden(true)
    }

    private var foreground: Color {
        provider.hasPrefix("vercel") ? Color(hex: 0x141413) : .white
    }

    static func color(_ provider: String) -> Color {
        switch provider {
        case "anthropic": Color(hex: 0xC9744A)
        case "deepseek": Color(hex: 0x3B6FE0)
        case let p where p.hasPrefix("openai"): Color(hex: 0x10A37F)
        case "google", "gemini": Color(hex: 0x4285F4)
        case "openrouter": Color(hex: 0x6E56CF)
        case let p where p.hasPrefix("vercel"): Color(hex: 0xEDEDED)
        default: Color(hex: 0x5E5B55)
        }
    }

    static func displayName(_ provider: String) -> String {
        switch provider {
        case "anthropic": "Anthropic"
        case "deepseek": "DeepSeek"
        case "openai": "OpenAI"
        case "openai-codex": "OpenAI Codex"
        case "openrouter": "OpenRouter"
        case "google", "gemini": "Google"
        case let p where p.hasPrefix("vercel"): "Vercel AI Gateway"
        default: provider.prefix(1).uppercased() + provider.dropFirst()
        }
    }
}

/// A circular icon-only button used across the wells.
struct IconButton: View {
    let systemImage: String
    let label: String
    var size: CGFloat = 30
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(hovered ? Theme.text : Theme.secondary)
                .frame(width: size, height: size)
                .background(hovered ? Color.white.opacity(0.07) : .clear, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}
