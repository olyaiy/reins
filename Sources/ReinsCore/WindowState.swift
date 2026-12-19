import AppKit
import Foundation
import PiKit

/// What the window was showing, kept on disk so Reins opens exactly where
/// it was: after a quit, a crash, a forced restart or a rebuilt copy taking
/// over.
///
/// It's small (a few hundred bytes), written only when something in it
/// changes and things have settled for half a second, and written off the
/// main thread. Pictures in unsent messages are kept as files of their own,
/// each written once, so typing in a draft never writes them again.
struct WindowState: Codable, Equatable {
    /// Session files of the open chats, newest first.
    var chats: [String]
    /// Session file of the chat on screen.
    var current: String?
    /// A page other than a chat, such as "settings".
    var page: String?
    var sidebarVisible: Bool
    var sidebarWidth: Double
    var panelOpen: Bool?
    var panelWidth: Double?
    /// The window's frame and whether Reins was frontmost, so a new copy
    /// can take over exactly in place.
    var frame: String?
    var wasActive: Bool?
    /// The old window's number, so a rebuilt copy can take its place in the
    /// window stack instead of jumping in front.
    var windowNumber: Int?
    /// Reins was hidden (⌘H): a rebuilt copy stays hidden too.
    var wasHidden: Bool?
    /// Unsent messages, by session file; "new" is the blank new chat.
    var drafts: [String: Draft]?
    /// Where you were reading in chats not at their latest message, by
    /// session file.
    var places: [String: ReadingPosition]?

    struct Draft: Codable, Equatable {
        var text: String
        var images: [Picture]
    }

    /// A picture in a draft; its bytes are in a file named by its id.
    struct Picture: Codable, Equatable {
        var id: UUID
        var mimeType: String
    }
}

/// Reads and writes `WindowState`, and the draft pictures beside it.
final class WindowStateStore: @unchecked Sendable {
    static let shared = WindowStateStore()

    private let folder = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Reins")
    private var file: URL { folder.appending(path: "window-state.json") }
    private var pictures: URL { folder.appending(path: "draft-pictures") }
    /// Writes happen in order, one at a time, away from the main thread.
    private let queue = DispatchQueue(label: "reins.window-state", qos: .utility)
    // Touched only on `queue`.
    private var lastWritten: Data?
    private var picturesOnDisk: Set<UUID>?

    /// The state saved last time, or nil. Read at launch, before any window.
    func load() -> (state: WindowState, pictures: [UUID: Data])? {
        if let legacy = loadLegacy() { return legacy }
        guard let data = try? Data(contentsOf: file),
              let state = try? JSONDecoder().decode(WindowState.self, from: data)
        else { return nil }
        queue.async { self.lastWritten = data }
        var bytes: [UUID: Data] = [:]
        for draft in (state.drafts ?? [:]).values {
            for picture in draft.images {
                bytes[picture.id] = try? Data(contentsOf: pictures.appending(path: picture.id.uuidString))
            }
        }
        return (state, bytes)
    }

    /// Saves in the background; nothing is written if nothing changed.
    func save(_ state: WindowState, pictures: [ImageAttachment]) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        queue.async { self.write(data, pictures: pictures) }
    }

    /// Saves before returning, for the moment Reins quits.
    func saveNow(_ state: WindowState, pictures: [ImageAttachment]) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        queue.sync { self.write(data, pictures: pictures) }
    }

    private func write(_ data: Data, pictures attached: [ImageAttachment]) {
        guard data != lastWritten else { return }
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: pictures, withIntermediateDirectories: true)
        var onDisk = picturesOnDisk ?? Set(
            ((try? fileManager.contentsOfDirectory(atPath: pictures.path)) ?? []).compactMap(UUID.init(uuidString:)))
        // A picture's bytes never change, so each is written once.
        for picture in attached where !onDisk.contains(picture.id) {
            if (try? picture.data.write(to: pictures.appending(path: picture.id.uuidString), options: .atomic)) != nil {
                onDisk.insert(picture.id)
            }
        }
        guard (try? data.write(to: file, options: .atomic)) != nil else { return }
        lastWritten = data
        // Pictures no draft holds any more.
        let kept = Set(attached.map(\.id))
        for stale in onDisk.subtracting(kept) {
            try? fileManager.removeItem(at: pictures.appending(path: stale.uuidString))
            onDisk.remove(stale)
        }
        picturesOnDisk = onDisk
    }

    // MARK: Earlier versions

    /// Versions before this one kept the state in the defaults, only for a
    /// rebuilt copy taking over, with pictures inline. A copy of one of
    /// those handing over to this one leaves it there.
    private static let legacyKey = "restoreAfterRestart"

    private struct LegacyState: Codable {
        var chats: [String]
        var current: String?
        var page: String?
        var sidebarVisible: Bool
        var sidebarWidth: Double
        var frame: String?
        var wasActive: Bool?
        var windowNumber: Int?
        var wasHidden: Bool?
        var drafts: [String: LegacyDraft]?
    }

    private struct LegacyDraft: Codable {
        var text: String
        var images: [ImageAttachment]
    }

    private func loadLegacy() -> (state: WindowState, pictures: [UUID: Data])? {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: Self.legacyKey) else { return nil }
        defaults.removeObject(forKey: Self.legacyKey)
        guard let old = try? JSONDecoder().decode(LegacyState.self, from: data) else { return nil }
        var bytes: [UUID: Data] = [:]
        let drafts = old.drafts?.mapValues { draft in
            WindowState.Draft(text: draft.text, images: draft.images.map { image in
                bytes[image.id] = image.data
                return WindowState.Picture(id: image.id, mimeType: image.mimeType)
            })
        }
        let state = WindowState(
            chats: old.chats, current: old.current, page: old.page,
            sidebarVisible: old.sidebarVisible, sidebarWidth: old.sidebarWidth,
            frame: old.frame, wasActive: old.wasActive, windowNumber: old.windowNumber,
            wasHidden: old.wasHidden, drafts: drafts
        )
        return (state, bytes)
    }
}
