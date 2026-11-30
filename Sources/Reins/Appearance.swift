import AppKit
import Observation
import SwiftUI

/// How the window looks: a colour (hue and how much of it shows), how
/// dark the surfaces are, and how see-through and grainy the window
/// background behind the sidebar is. Every surface colour in `Theme`
/// derives from this, so changing it restyles the whole app live.
struct AppearanceSettings: Codable, Equatable, Sendable {
    /// 0–1 around the colour wheel.
    var hue = 45.0 / 360
    /// 0 is neutral grey, 1 is as colourful as the surfaces get.
    var tint = 0.09
    /// 0 is near black, 1 is a lifted charcoal.
    var shade = 0.32
    /// How much of the desktop shows through behind the sidebar.
    var translucency = 0.0
    /// How much shows through the main window: the chat and page wells.
    var windowTranslucency = 0.0
    /// Film grain over the window background.
    var grain = 0.0

    init(hue: Double = 45.0 / 360, tint: Double = 0.09, shade: Double = 0.32, translucency: Double = 0, windowTranslucency: Double = 0, grain: Double = 0) {
        self.hue = hue
        self.tint = tint
        self.shade = shade
        self.translucency = translucency
        self.windowTranslucency = windowTranslucency
        self.grain = grain
    }

    // Field by field, so settings saved before a field existed still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let base = AppearanceSettings()
        hue = try c.decodeIfPresent(Double.self, forKey: .hue) ?? base.hue
        tint = try c.decodeIfPresent(Double.self, forKey: .tint) ?? base.tint
        shade = try c.decodeIfPresent(Double.self, forKey: .shade) ?? base.shade
        translucency = try c.decodeIfPresent(Double.self, forKey: .translucency) ?? 0
        windowTranslucency = try c.decodeIfPresent(Double.self, forKey: .windowTranslucency) ?? 0
        grain = try c.decodeIfPresent(Double.self, forKey: .grain) ?? 0
    }
}

/// How fast animations run, or whether they run at all.
enum AnimationSpeed: String, CaseIterable, Identifiable {
    case off, fast, normal, relaxed
    var id: Self { self }
    var title: String { rawValue.capitalized }
    /// How much longer than normal each animation takes.
    var scale: Double {
        switch self {
        case .off: 0
        case .fast: 0.5
        case .normal: 1
        case .relaxed: 1.8
        }
    }
}

/// Every colour one setting produces, in light or dark.
struct Palette: Sendable {
    let window, well, panel, raised, bubble, control, controlHover, code: Color
    let text, body, nav, secondary, tertiary, meta: Color
    /// Pure white in dark mode, black in light: for hovers, strokes and emphasis.
    let ink: Color
    let live, danger, success: Color
    /// A bright version of the hue, for swatches and the colour pad.
    let swatch: Color
    let isDark: Bool

    init(_ s: AppearanceSettings, dark: Bool = true) {
        isDark = dark
        swatch = Color(hue: s.hue, saturation: 0.1 + s.tint * 0.8, brightness: 0.9)
        if dark {
            let base = 0.04 + s.shade * 0.12
            let saturation = s.tint * 0.62
            func surface(_ lift: Double) -> Color {
                // Lighter surfaces carry a little less colour, as paint does.
                Color(hue: s.hue, saturation: saturation * (1 - lift * 2), brightness: base + lift)
            }
            window = surface(0)
            well = surface(0.036)
            panel = surface(0.059)
            raised = surface(0.075)
            bubble = surface(0.09)
            control = surface(0.118)
            controlHover = surface(0.153)
            code = surface(0.008)
            text = Color(hex: 0xECE9E3)
            body = Color(hex: 0xE4E0D9)
            nav = Color(hex: 0xCFCBC4)
            secondary = Color(hex: 0xA19D95)
            tertiary = Color(hex: 0x807C75)
            meta = Color(hex: 0x86827A)
            ink = .white
            live = Color(hex: 0xE8C547)
            danger = Color(hex: 0xE59C8C)
            success = Color(hex: 0x8FCB9B)
        } else {
            // Paper: the window is the darkest surface and wells sit lighter on it.
            let base = 0.86 + s.shade * 0.09
            let saturation = s.tint * 0.22
            func surface(_ lift: Double) -> Color {
                Color(hue: s.hue, saturation: saturation * (1 - max(0, lift) * 4), brightness: min(1, base + lift))
            }
            window = surface(0)
            well = surface(0.075)
            panel = surface(0.1)
            raised = surface(0.12)
            bubble = surface(0.025)
            control = surface(-0.005)
            controlHover = surface(-0.04)
            code = surface(0.035)
            text = Color(hex: 0x1F1E1C)
            body = Color(hex: 0x2A2926)
            nav = Color(hex: 0x3A3834)
            secondary = Color(hex: 0x6B6862)
            tertiary = Color(hex: 0x8E8A83)
            meta = Color(hex: 0x86827A)
            ink = .black
            live = Color(hex: 0xB8901A)
            danger = Color(hex: 0xC0533F)
            success = Color(hex: 0x3F8F55)
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: Self { self }
    var title: String { rawValue.capitalized }
}

@MainActor
@Observable
final class Appearance {
    static let shared = Appearance()

    var settings: AppearanceSettings {
        didSet {
            guard settings != oldValue else { return }
            refresh()
            save()
        }
    }
    var mode: AppearanceMode {
        didSet { refresh(); UserDefaults.standard.set(mode.rawValue, forKey: "appearanceMode") }
    }
    /// Off turns every animation and transition in the app into an instant change.
    var animationSpeed: AnimationSpeed {
        didSet { UserDefaults.standard.set(animationSpeed.rawValue, forKey: "animationSpeed") }
    }
    private(set) var palette: Palette
    /// Whether macOS is in dark mode, for the System setting.
    private(set) var systemIsDark = true

    var isDark: Bool { mode == .dark || (mode == .system && systemIsDark) }

    /// The preset these settings match, if any.
    var presetName: String? {
        AppearancePreset.all.first { $0.settings == settings }?.name
    }

    private static let key = "appearance"
    @ObservationIgnored private var systemObservation: NSKeyValueObservation?

    private init() {
        SettingsMigration.run()
        let defaults = UserDefaults.standard
        let stored = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(AppearanceSettings.self, from: $0) } ?? AppearanceSettings()
        settings = stored
        mode = defaults.string(forKey: "appearanceMode").flatMap(AppearanceMode.init) ?? .dark
        animationSpeed = defaults.string(forKey: "animationSpeed").flatMap(AnimationSpeed.init)
            ?? (defaults.bool(forKey: "animationsOff") ? .off : .normal)
        palette = Palette(stored)
        refresh()
    }

    /// Follows macOS light and dark. Started once a window is up: watching
    /// the app's appearance while the first scene is still being built
    /// stops the window from opening.
    func watchSystemAppearance() {
        guard systemObservation == nil else { return }
        systemObservation = NSApplication.shared.observe(\.effectiveAppearance, options: [.initial, .new]) { [weak self] app, _ in
            let dark = app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            Task { @MainActor in
                guard let self, self.systemIsDark != dark else { return }
                self.systemIsDark = dark
                self.refresh()
            }
        }
    }

    private func refresh() {
        palette = Palette(settings, dark: isDark)
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: Self.key)
    }
}

struct AppearancePreset: Identifiable {
    let name: String
    let settings: AppearanceSettings
    var id: String { name }

    private static func make(_ name: String, hue: Double, tint: Double, shade: Double, translucency: Double = 0, windowTranslucency: Double = 0, grain: Double = 0) -> Self {
        Self(name: name, settings: AppearanceSettings(hue: hue / 360, tint: tint, shade: shade, translucency: translucency, windowTranslucency: windowTranslucency, grain: grain))
    }

    static let all: [Self] = [
        make("Graphite", hue: 45, tint: 0.09, shade: 0.32),
        make("Coal", hue: 0, tint: 0, shade: 0),
        make("Slate", hue: 215, tint: 0.2, shade: 0.55),
        make("Midnight", hue: 228, tint: 0.55, shade: 0.22, grain: 0.35),
        make("Ocean", hue: 192, tint: 0.5, shade: 0.3),
        make("Moss", hue: 128, tint: 0.35, shade: 0.28, grain: 0.4),
        make("Dune", hue: 32, tint: 0.5, shade: 0.42, grain: 0.6),
        make("Ember", hue: 12, tint: 0.55, shade: 0.28),
        make("Plum", hue: 300, tint: 0.4, shade: 0.28),
        make("Glass", hue: 220, tint: 0.12, shade: 0.35, translucency: 0.7, windowTranslucency: 0.45),
    ]
}

// MARK: Window background

/// What sits behind the sidebar and around the wells: the theme colour,
/// optionally see-through to the desktop, with optional grain on top.
struct WindowBackdrop: View {
    var settings = Appearance.shared.settings
    var palette = Appearance.shared.palette

    var body: some View {
        ZStack {
            if settings.translucency > 0 {
                VisualEffectBackground()
            }
            palette.window.opacity(1 - settings.translucency * 0.8)
            if settings.grain > 0 {
                Grain().opacity(settings.grain)
            }
        }
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Fine film grain: a tile of random light and dark specks.
struct Grain: View {
    var body: some View {
        ZStack {
            Image(decorative: Self.light, scale: 2)
                .resizable(resizingMode: .tile)
                .blendMode(.plusLighter)
                .opacity(0.09)
            Image(decorative: Self.dark, scale: 2)
                .resizable(resizingMode: .tile)
                .opacity(0.35)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let light = noise(seed: 7, white: true)
    private static let dark = noise(seed: 13, white: false)

    /// A 192 px square where each pixel is white or black with a random alpha.
    private static func noise(seed: UInt64, white: Bool) -> CGImage {
        let side = 192
        var state = seed &* 0x9E37_79B9_7F4A_7C15
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for i in 0..<(side * side) {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            let alpha = UInt8(truncatingIfNeeded: state >> 24)
            // Premultiplied: colour channels can't exceed alpha.
            let value: UInt8 = white ? alpha : 0
            pixels[i * 4] = value
            pixels[i * 4 + 1] = value
            pixels[i * 4 + 2] = value
            pixels[i * 4 + 3] = white ? alpha : alpha / 3
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
    }
}

// MARK: Page

struct AppearancePage: View {
    private var appearance = Appearance.shared

    var body: some View {
        @Bindable var appearance = appearance
        VStack(spacing: 0) {
            WellHeader(title: "Appearance") { EmptyView() } trailing: {
                if appearance.settings != AppearanceSettings() {
                    Button {
                        withAnimation(.easeOut(duration: 0.25)) { appearance.settings = AppearanceSettings() }
                    } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .contentShape(.rect)
                    }
                    .buttonStyle(PressableStyle())
                    .help("Back to Graphite")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(text: "Mode").padding(.top, 4)
                    ModePicker(mode: $appearance.mode)
                        .padding(.horizontal, 10)

                    SectionTitle(text: "Themes")
                    PresetGrid(selection: $appearance.settings)
                        .padding(.horizontal, 10)

                    SectionTitle(text: appearance.presetName.map { "Colour · \($0)" } ?? "Colour · Custom")
                    ColourPad(hue: $appearance.settings.hue, tint: $appearance.settings.tint)
                        .frame(height: 168)
                        .padding(.horizontal, 10)

                    SettingRow(title: "Shade", subtitle: "How deep the background and wells sit") {
                        TrackSlider(value: $appearance.settings.shade, leading: "moon", trailing: "sun.min") {
                            ShadeTrack(settings: appearance.settings)
                        }
                    }
                    .padding(.top, 8)

                    SectionTitle(text: "Window")
                    SettingRow(title: "Sidebar", subtitle: "How much of the desktop shows behind the sidebar") {
                        TrackSlider(value: $appearance.settings.translucency, leading: "square.fill", trailing: "square.dashed") {
                            TranslucencyTrack(color: appearance.palette.window)
                        }
                    }
                    SettingRow(title: "Main window", subtitle: "How much shows through the chat and pages") {
                        TrackSlider(value: $appearance.settings.windowTranslucency, leading: "square.fill", trailing: "square.dashed") {
                            TranslucencyTrack(color: appearance.palette.well)
                        }
                    }
                    SettingRow(title: "Grain", subtitle: "A fine film texture, like paper") {
                        TrackSlider(value: $appearance.settings.grain, leading: "circle", trailing: "circle.dotted") {
                            GrainTrack(color: appearance.palette.window)
                        }
                    }

                    SectionTitle(text: "Motion")
                    SettingRow(title: "Animations", subtitle: "How quickly things move, or not at all") {
                        SpeedPicker(speed: $appearance.animationSpeed)
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
        }
    }
}

/// System, Light and Dark, each drawn as a tiny window in that mode.
private struct ModePicker: View {
    @Binding var mode: AppearanceMode

    var body: some View {
        HStack(spacing: 14) {
            ForEach(AppearanceMode.allCases) { option in
                ModeTile(mode: option, isSelected: option == mode) {
                    withAnimation(.easeOut(duration: 0.25)) { mode = option }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct ModeTile: View {
    let mode: AppearanceMode
    let isSelected: Bool
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        let settings = Appearance.shared.settings
        Button(action: action) {
            VStack(spacing: 7) {
                Group {
                    switch mode {
                    case .light: preview(Palette(settings, dark: false))
                    case .dark: preview(Palette(settings, dark: true))
                    case .system:
                        // Half and half, split on the diagonal.
                        ZStack {
                            preview(Palette(settings, dark: false))
                            preview(Palette(settings, dark: true))
                                .mask(DiagonalHalf())
                        }
                    }
                }
                .frame(width: 104, height: 60)
                .clipShape(.rect(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Theme.ink.opacity(hovered ? 0.2 : 0.1))
                )
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.text, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                )
                .scaleEffect(hovered && !isSelected ? 1.03 : 1)

                Label(mode.title, systemImage: mode == .system ? "circle.lefthalf.filled" : mode == .light ? "sun.max" : "moon")
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected || hovered ? Theme.text : Theme.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle(scale: 0.97))
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: hovered)
        .accessibilityLabel(mode.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func preview(_ palette: Palette) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(0..<3) { index in
                    Capsule()
                        .fill(palette.ink.opacity(index == 0 ? 0.4 : 0.15))
                        .frame(width: 16, height: 3)
                }
            }
            .padding(.top, 10)
            .padding(.leading, 7)
            .frame(width: 30, alignment: .topLeading)
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(palette.well)
                .overlay(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(palette.raised)
                        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(palette.ink.opacity(0.08)))
                        .frame(height: 9)
                        .padding(5)
                }
                .padding(4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.window)
    }
}

private struct DiagonalHalf: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// Theme tiles: a tiny window in each preset's colours.
private struct PresetGrid: View {
    @Binding var selection: AppearanceSettings

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 124), spacing: 14)], alignment: .leading, spacing: 16) {
            ForEach(AppearancePreset.all) { preset in
                PresetTile(preset: preset, isSelected: preset.settings == selection) {
                    withAnimation(.easeOut(duration: 0.25)) { selection = preset.settings }
                }
            }
        }
    }
}

private struct PresetTile: View {
    let preset: AppearancePreset
    let isSelected: Bool
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        let palette = Palette(preset.settings, dark: Appearance.shared.isDark)
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack(alignment: .topLeading) {
                    WindowBackdrop(settings: preset.settings, palette: palette)
                    HStack(spacing: 4) {
                        // Sidebar rows.
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(0..<4) { index in
                                Capsule()
                                    .fill(palette.ink.opacity(index == 1 ? 0.35 : 0.14))
                                    .frame(width: index == 1 ? 22 : 18 + CGFloat(index % 2) * 6, height: 3)
                            }
                        }
                        .padding(.top, 14)
                        .padding(.leading, 7)
                        .frame(width: 34, alignment: .topLeading)
                        // The well, holding a bubble and a composer.
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.well)
                            .overlay(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(palette.raised)
                                    .frame(height: 9)
                                    .padding(5)
                            }
                            .overlay(alignment: .topTrailing) {
                                Capsule().fill(palette.bubble).frame(width: 24, height: 6).padding(7)
                            }
                            .padding(4)
                    }
                    Circle()
                        .fill(palette.swatch)
                        .frame(width: 5, height: 5)
                        .padding(.top, 5)
                        .padding(.leading, 7)
                }
                .frame(height: 68)
                .clipShape(.rect(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(palette.ink.opacity(hovered ? 0.18 : 0.08))
                )
                // Concentric ring: 9 + 3 pt gap.
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.text, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                )
                .scaleEffect(hovered && !isSelected ? 1.03 : 1)

                Text(preset.name)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected || hovered ? Theme.text : Theme.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle(scale: 0.97))
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: hovered)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A field of dots, hue across and colourfulness up. Drag the handle
/// anywhere; dots near it swell so you can see where you are.
private struct ColourPad: View {
    @Binding var hue: Double
    @Binding var tint: Double
    @ViewState private var dragging = false

    private let columns = 26
    private let rows = 8

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let inset: CGFloat = 18
            let width = size.width - inset * 2
            let height = size.height - inset * 2
            let handle = CGPoint(x: inset + width * hue, y: inset + height * (1 - tint))

            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.raised.opacity(0.6))

                Canvas { context, _ in
                    for row in 0..<rows {
                        for column in 0..<columns {
                            let h = Double(column) / Double(columns - 1)
                            let t = 1 - Double(row) / Double(rows - 1)
                            let point = CGPoint(x: inset + width * h, y: inset + height * (1 - t))
                            let distance = hypot(point.x - handle.x, point.y - handle.y)
                            let swell = max(0, 1 - distance / 70)
                            let radius = 2.2 + swell * 2.6
                            let color = Color(hue: h, saturation: 0.06 + t * 0.8, brightness: 0.62 + t * 0.3 + swell * 0.08)
                            context.fill(
                                Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
                                with: .color(color.opacity(0.7 + swell * 0.3))
                            )
                        }
                    }
                }

                Circle()
                    .fill(Color(hue: hue, saturation: 0.06 + tint * 0.8, brightness: 0.92))
                    .frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                    .scaleEffect(dragging ? 1.2 : 1)
                    .position(handle)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragging = true
                        hue = min(max((value.location.x - inset) / width, 0), 1)
                        tint = min(max(1 - (value.location.y - inset) / height, 0), 1)
                    }
                    .onEnded { _ in dragging = false }
            )
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: dragging)
        }
        .accessibilityElement()
        .accessibilityLabel("Theme colour")
        .accessibilityValue("Hue \(Int(hue * 360)) degrees, tint \(Int(tint * 100)) percent")
    }
}

/// A slider whose track shows what it changes, with an icon at each end.
private struct TrackSlider<Track: View>: View {
    @Binding var value: Double
    let leading: String
    let trailing: String
    @ViewBuilder var track: () -> Track
    @ViewState private var dragging = false
    @ViewState private var hovered = false

    private let width: CGFloat = 220
    private let height: CGFloat = 22

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: leading)
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiary)
            ZStack(alignment: .leading) {
                track()
                    .frame(width: width, height: height)
                    .clipShape(.capsule)
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(hovered ? 0.16 : 0.09)))
                Circle()
                    .fill(Color.white)
                    .frame(width: height - 6, height: height - 6)
                    .shadow(color: .black.opacity(0.4), radius: 2.5, y: 1)
                    .scaleEffect(dragging ? 1.15 : 1)
                    .offset(x: 3 + (width - height) * value)
            }
            .frame(width: width, height: height)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        dragging = true
                        value = min(max((drag.location.x - height / 2) / (width - height), 0), 1)
                    }
                    .onEnded { _ in dragging = false }
            )
            .onHover { hovered = $0 }
            Image(systemName: trailing)
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiary)
        }
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: dragging)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { value = max(0, value - 0.05); return .handled }
        .onKeyPress(.rightArrow) { value = min(1, value + 0.05); return .handled }
        .accessibilityElement()
        .accessibilityValue("\(Int(value * 100)) percent")
        .accessibilityAdjustableAction { direction in
            value = direction == .increment ? min(1, value + 0.05) : max(0, value - 0.05)
        }
    }
}

/// The background colour from darkest to lightest at the current hue.
private struct ShadeTrack: View {
    let settings: AppearanceSettings
    var body: some View {
        LinearGradient(
            colors: stride(from: 0.0, through: 1.0, by: 0.25).map { shade in
                var s = settings
                s.shade = shade
                return Palette(s, dark: Appearance.shared.isDark).window
            },
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

/// Solid on the left fading to a checkerboard on the right.
private struct TranslucencyTrack: View {
    let color: Color
    var body: some View {
        ZStack {
            Canvas { context, size in
                let cell: CGFloat = 5
                for x in stride(from: 0, to: size.width, by: cell) {
                    for y in stride(from: 0, to: size.height, by: cell) where (Int(x / cell) + Int(y / cell)).isMultiple(of: 2) {
                        context.fill(Path(CGRect(x: x, y: y, width: cell, height: cell)), with: .color(Theme.ink.opacity(0.16)))
                    }
                }
            }
            LinearGradient(colors: [color.mix(with: Theme.ink, by: 0.12), color.opacity(0.1)], startPoint: .leading, endPoint: .trailing)
        }
    }
}

/// Clean on the left, grainy on the right.
private struct GrainTrack: View {
    let color: Color
    var body: some View {
        ZStack {
            color.mix(with: Theme.ink, by: 0.12)
            Grain()
                .mask(LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing))
                .scaleEffect(1.6)
        }
    }
}

/// Off, Fast, Normal, Relaxed. Each choice previews itself: its dot slides
/// across at that speed when you point at it.
private struct SpeedPicker: View {
    @Binding var speed: AnimationSpeed
    @ViewState private var hovered: AnimationSpeed?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AnimationSpeed.allCases) { option in
                let on = option == speed
                Button { speed = option } label: {
                    HStack(spacing: 7) {
                        SpeedGlyph(speed: option, moving: hovered == option)
                        Text(option.title).font(.system(size: 12.5, weight: on ? .semibold : .regular))
                    }
                    .foregroundStyle(on ? Theme.text : Theme.secondary)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(on ? Theme.controlHover : .clear, in: .rect(cornerRadius: Radius.row - 1, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .onHover { hovered = $0 ? option : (hovered == option ? nil : hovered) }
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Theme.raised, in: .rect(cornerRadius: Radius.control, style: .continuous))
    }
}

/// A dot on a short track. On hover it slides to the end at the speed it
/// stands for; Off doesn't move.
private struct SpeedGlyph: View {
    let speed: AnimationSpeed
    let moving: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.ink.opacity(0.12)).frame(width: 18, height: 3)
            Circle().frame(width: 6, height: 6)
                .offset(x: moving && speed != .off ? 12 : 0)
                .animation(speed == .off ? nil : .easeInOut(duration: 0.35 * speed.scale).repeatForever(autoreverses: true), value: moving)
        }
        .frame(width: 18)
        .opacity(speed == .off ? 0.5 : 1)
    }
}

/// A well's fill. With main-window translucency the desktop shows through,
/// blurred, under a thinner coat of the theme colour.
struct WellBackground: View {
    var radius: CGFloat = Radius.well

    var body: some View {
        let amount = Appearance.shared.settings.windowTranslucency
        ZStack {
            if amount > 0 { VisualEffectBackground() }
            Theme.well.opacity(1 - amount * 0.75)
        }
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
    }
}
