import SwiftUI

/// The "two wells" palette: a near-black window, slightly lighter rounded
/// surfaces, and one warm yellow that only ever means "live".
enum Theme {
    static let window = Color(hex: 0x141413)
    static let well = Color(hex: 0x1D1C1B)
    static let raised = Color(hex: 0x272624)
    static let control = Color(hex: 0x32312E)
    static let controlHover = Color(hex: 0x3B3A37)
    static let bubble = Color(hex: 0x2B2A28)
    static let panel = Color(hex: 0x232220)

    static let text = Color(hex: 0xECE9E3)
    static let body = Color(hex: 0xE4E0D9)
    static let nav = Color(hex: 0xDAD6CF)
    static let secondary = Color(hex: 0xA19D95)
    static let tertiary = Color(hex: 0x807C75)

    static let live = Color(hex: 0xE8C547)
    static let danger = Color(hex: 0xE59C8C)

    static let hover = Color.white.opacity(0.05)
    static let selected = Color.white.opacity(0.08)
    static let hairline = Color.white.opacity(0.06)
}

/// One radius scale for the whole app. Nested shapes are concentric: an
/// inner radius is the outer radius minus the padding between them.
enum Radius {
    /// The chat and browser wells, and floating panels.
    static let well: CGFloat = 14
    /// The composer, which holds 32 pt controls with 6 pt of padding.
    static let composer: CGFloat = 16
    /// Buttons, fields and chips inside the composer or a panel.
    static let control: CGFloat = 10
    /// List rows: sidebar items, menu rows.
    static let row: CGFloat = 8
    /// Provider badges and other small marks.
    static let mark: CGFloat = 5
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

/// A small lettered square that identifies a model provider at a glance.
struct ProviderBadge: View {
    let provider: String
    var size: CGFloat = 16

    var body: some View {
        Text(String(Self.displayName(provider).prefix(1)))
            .font(.system(size: size * 0.58, weight: .bold, design: .rounded))
            .foregroundStyle(provider.hasPrefix("vercel") ? Theme.window : .white)
            .frame(width: size, height: size)
            .background(Self.color(provider), in: .rect(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }

    nonisolated static func color(_ provider: String) -> Color {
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

    nonisolated static func displayName(_ provider: String) -> String {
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

/// A square icon button with the control radius.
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
                .background(hovered ? Theme.selected : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Press feedback for every custom button: a slight shrink and dim while
/// held, springing back on release.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

extension View {
    /// A rounded hover fill that fades in and out.
    func hoverFill(_ hovered: Bool, selected: Bool = false, radius: CGFloat = Radius.row) -> some View {
        background(
            selected ? Theme.selected : hovered ? Theme.hover : .clear,
            in: .rect(cornerRadius: radius, style: .continuous)
        )
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}
