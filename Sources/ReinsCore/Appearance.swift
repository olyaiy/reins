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
    /// The message box: a step up from the page, with no border.
    let composer: Color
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
            // The sidebar and the page are one shade, with no edge between
            // them: only the message box sits a step up.
            window = surface(0.016)
            well = surface(0.016)
            panel = surface(0.059)
            raised = surface(0.075)
            composer = surface(0.055)
            bubble = surface(0.09)
            control = surface(0.118)
            controlHover = surface(0.153)
            // Code blocks sit just above the page, like a sheet laid on it.
            code = surface(0.038)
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
            composer = surface(0.12)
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
