import Foundation
import Observation
import SwiftUI

/// Sizes, radii and colours that can be tuned live, without compiling.
///
/// Defaults live here. In developer mode, `Sources/ReinsUI/design-values.json`
/// overrides them and is watched: saving it restyles the running
/// app within a frame. Views read values through `Radius`, `Theme` and the
/// helpers below, and SwiftUI redraws whatever used a value that changed.
@MainActor
@Observable
final class DesignValues {
    static let shared = DesignValues()

    /// Overrides read from the file, by key.
    private(set) var overrides: [String: Any] = [:]
    private(set) var loadedAt: Date?

    static let defaults: [String: Double] = [
        "radius.well": 14,
        "radius.composer": 16,
        "radius.control": 10,
        "radius.row": 8,
        "radius.mark": 5,
        "chat.columnWidth": 696,
        "chat.textSize": 14.5,
        "chat.lineSpacing": 5.5,
        "sidebar.chatTextSize": 13,
        "sidebar.chatRowHeight": 30,
        "sidebar.itemTextSize": 13.5,
        "sidebar.itemRowHeight": 32,
    ]

    var zoom: Int {
        didSet { UserDefaults.standard.set(zoom, forKey: "ui.zoomPercent") }
    }
    var scale: CGFloat { CGFloat(zoom) / 100 }
    private var textOverride: Double? {
        didSet { UserDefaults.standard.set(textOverride, forKey: "chat.textSize") }
    }
    private var spacingOverride: Double? {
        didSet { UserDefaults.standard.set(spacingOverride, forKey: "chat.lineSpacing") }
    }

    var textSize: Double {
        get { textOverride ?? base("chat.textSize") }
        set { textOverride = newValue == base("chat.textSize") ? nil : newValue }
    }
    var lineSpacing: Double {
        get { spacingOverride ?? base("chat.lineSpacing") }
        set { spacingOverride = newValue == base("chat.lineSpacing") ? nil : newValue }
    }
    var customSizing: Bool { zoom != 100 || textOverride != nil || spacingOverride != nil }
    func resetSizing() {
        zoom = 100
        textOverride = nil
        spacingOverride = nil
    }

    private init() {
        let defaults = UserDefaults.standard
        let percent = defaults.integer(forKey: "ui.zoomPercent")
        zoom = (90...130).contains(percent) ? percent : 100
        let size = defaults.double(forKey: "chat.textSize")
        textOverride = (12...24).contains(size) ? size : nil
        let spacing = defaults.double(forKey: "chat.lineSpacing")
        spacingOverride = (2...12).contains(spacing) ? spacing : nil
    }

    func number(_ key: String) -> CGFloat {
        switch key {
        case "chat.textSize": return textSize
        case "chat.lineSpacing": return lineSpacing
        default: return base(key)
        }
    }

    private func base(_ key: String) -> CGFloat {
        if let value = overrides[key] as? Double { return value }
        if let value = overrides[key] as? Int { return CGFloat(value) }
        return Self.defaults[key] ?? 0
    }

    /// A colour override such as `"#E8C547"`, if the file sets one.
    func color(_ key: String) -> Color? {
        guard var hex = overrides[key] as? String else { return nil }
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard let value = UInt32(hex, radix: 16) else { return nil }
        return Color(hex: value)
    }

    static var fileURL: URL? { LiveReload.sourceRoot?.appending(path: "Sources/ReinsUI/design-values.json") }

    /// Reads the file again. Bad JSON keeps the last good values.
    func reload() {
        guard let url = Self.fileURL, let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return }
        overrides = object.filter { !$0.key.hasPrefix("_") }
        loadedAt = .now
    }
}
