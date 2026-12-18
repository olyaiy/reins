import SwiftUI
import AppKit
import PiKit
@testable import ReinsCore

/// The "two wells" palette: a near-black window, slightly lighter rounded
/// surfaces, and one warm yellow that only ever means "live".
enum Theme {
    // Surfaces follow the Appearance settings, so reading one in a view's
    // body redraws that view when the theme changes.
    @MainActor static var window: Color { Appearance.shared.palette.window }
    @MainActor static var well: Color { Appearance.shared.palette.well }
    @MainActor static var raised: Color { Appearance.shared.palette.raised }
    @MainActor static var composer: Color { Appearance.shared.palette.composer }
    @MainActor static var control: Color { Appearance.shared.palette.control }
    @MainActor static var controlHover: Color { Appearance.shared.palette.controlHover }
    /// Your messages: a warm step up from the page, the same family as the
    /// composer, so the chat reads as one surface.
    @MainActor static var bubble: Color { Appearance.shared.palette.bubble }
    @MainActor static var panel: Color { Appearance.shared.palette.panel }

    @MainActor static var code: Color { Appearance.shared.palette.code }

    @MainActor static var text: Color { Appearance.shared.palette.text }
    /// Reading text. Well below white in dark mode, so it doesn't glow on the
    /// near-black page and bold phrases can stand out by brightness alone.
    @MainActor static var body: Color {
        Appearance.shared.palette.isDark ? Color(red: 0xB9 / 255, green: 0xB4 / 255, blue: 0xAC / 255) : Appearance.shared.palette.body
    }
    /// What the agent says to itself between steps: smaller and a step
    /// greyer than the answer, so you can skim straight to the answer.
    @MainActor static var note: Color {
        Appearance.shared.palette.isDark ? Color(red: 0x93 / 255, green: 0x8F / 255, blue: 0x88 / 255) : Appearance.shared.palette.secondary
    }
    @MainActor static var nav: Color { Appearance.shared.palette.nav }
    @MainActor static var secondary: Color { Appearance.shared.palette.secondary }
    @MainActor static var tertiary: Color { Appearance.shared.palette.tertiary }
    /// Small facts under a title, like a model's context and price.
    @MainActor static var meta: Color { Appearance.shared.palette.meta }
    /// White in dark mode, black in light.
    @MainActor static var ink: Color { Appearance.shared.palette.ink }

    @MainActor static var live: Color { DesignValues.shared.color("color.live") ?? Appearance.shared.palette.live }
    @MainActor static var danger: Color { Appearance.shared.palette.danger }
    @MainActor static var success: Color { Appearance.shared.palette.success }

    @MainActor static var hover: Color { ink.opacity(0.07) }
    @MainActor static var selected: Color { ink.opacity(0.08) }
    @MainActor static var hairline: Color { ink.opacity(0.06) }
}

/// One radius scale for the whole app. Nested shapes are concentric: an
/// inner radius is the outer radius minus the padding between them.
/// Values come from `DesignValues`, so they can be tuned live in developer mode.
@MainActor
enum Radius {
    /// The chat and side-panel wells, and floating panels.
    static var well: CGFloat { DesignValues.shared.number("radius.well") }
    /// The composer, which holds 32 pt controls with 6 pt of padding.
    static var composer: CGFloat { DesignValues.shared.number("radius.composer") }
    /// Buttons, fields and chips inside the composer or a panel.
    static var control: CGFloat { DesignValues.shared.number("radius.control") }
    /// List rows: sidebar items, menu rows.
    static var row: CGFloat { DesignValues.shared.number("radius.row") }
    /// Provider badges and other small marks.
    static var mark: CGFloat { DesignValues.shared.number("radius.mark") }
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
        Provider.displayName(provider)
    }
}

/// A square icon button with the control radius.
struct HandCursor: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @ViewState private var inside = false
    @ViewState private var pushed = false

    func body(content: Content) -> some View {
        content
            .onHover { inside = $0; update($0 && enabled) }
            .onChange(of: enabled) { _, active in update(active && inside) }
            .onDisappear { inside = false; update(false) }
    }

    private func update(_ active: Bool) {
        guard pushed != active else { return }
        pushed = active
        if active { NSCursor.pointingHand.push() } else { NSCursor.pop() }
    }
}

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
            .modifier(HandCursor())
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
