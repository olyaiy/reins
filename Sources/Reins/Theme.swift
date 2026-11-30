import SwiftUI

/// The "two wells" palette: a near-black window, slightly lighter rounded
/// surfaces, and one warm yellow that only ever means "live".
enum Theme {
    // Surfaces follow the Appearance settings, so reading one in a view's
    // body redraws that view when the theme changes.
    @MainActor static var window: Color { Appearance.shared.palette.window }
    @MainActor static var well: Color { Appearance.shared.palette.well }
    @MainActor static var raised: Color { Appearance.shared.palette.raised }
    @MainActor static var control: Color { Appearance.shared.palette.control }
    @MainActor static var controlHover: Color { Appearance.shared.palette.controlHover }
    @MainActor static var bubble: Color { Appearance.shared.palette.bubble }
    @MainActor static var panel: Color { Appearance.shared.palette.panel }

    @MainActor static var code: Color { Appearance.shared.palette.code }

    @MainActor static var text: Color { Appearance.shared.palette.text }
    @MainActor static var body: Color { Appearance.shared.palette.body }
    @MainActor static var nav: Color { Appearance.shared.palette.nav }
    @MainActor static var secondary: Color { Appearance.shared.palette.secondary }
    @MainActor static var tertiary: Color { Appearance.shared.palette.tertiary }
    /// Small facts under a title, like a model's context and price.
    @MainActor static var meta: Color { Appearance.shared.palette.meta }
    /// White in dark mode, black in light.
    @MainActor static var ink: Color { Appearance.shared.palette.ink }

    @MainActor static var live: Color { Appearance.shared.palette.live }
    @MainActor static var danger: Color { Appearance.shared.palette.danger }
    @MainActor static var success: Color { Appearance.shared.palette.success }

    @MainActor static var hover: Color { ink.opacity(0.07) }
    @MainActor static var selected: Color { ink.opacity(0.08) }
    @MainActor static var hairline: Color { ink.opacity(0.06) }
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
        PressableBody(configuration: configuration, scale: scale)
    }
}

/// Every button lifts a little under the pointer, on top of any hover
/// fill of its own, so nothing clickable feels dead.
private struct PressableBody: View {
    let configuration: ButtonStyleConfiguration
    let scale: CGFloat
    @Environment(\.isEnabled) private var isEnabled
    @ViewState private var hovered = false

    var body: some View {
        let lift = hovered && isEnabled && !configuration.isPressed
        configuration.label
            .brightness(lift ? (Appearance.shared.isDark ? 0.07 : -0.03) : 0)
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// A rounded fill under the pointer, for controls that aren't buttons
/// (menus, rows with switches).
struct HoverHighlight: ViewModifier {
    var radius: CGFloat = Radius.row
    @ViewState private var hovered = false

    func body(content: Content) -> some View {
        content
            .background(hovered ? Theme.hover : .clear, in: .rect(cornerRadius: radius, style: .continuous))
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

extension View {
    func hoverHighlight(radius: CGFloat = Radius.row) -> some View {
        modifier(HoverHighlight(radius: radius))
    }
}

extension View {
    /// Shows the icons of menu items. macOS hides them by default, but
    /// every menu in Reins leads with an icon.
    func menuIcons() -> some View {
        labelStyle(.titleAndIcon)
    }

    /// A rounded hover fill that fades in and out.
    func hoverFill(_ hovered: Bool, selected: Bool = false, radius: CGFloat = Radius.row) -> some View {
        background(
            selected ? Theme.selected : hovered ? Theme.hover : .clear,
            in: .rect(cornerRadius: radius, style: .continuous)
        )
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}
