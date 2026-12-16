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

    private init() {}

    func number(_ key: String) -> CGFloat {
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
