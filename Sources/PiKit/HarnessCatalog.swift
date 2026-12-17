import Foundation
import Observation

/// Every model a harness can run, shared by all its chats and kept on disk.
///
/// Pi's list is several hundred kilobytes of JSON. Each chat used to ask
/// for it, parse it and keep its own copy. Now one copy serves every chat,
/// is shown the moment the app opens (from the last launch's file), and is
/// asked for once per launch, or again when sign-ins change.
@MainActor
@Observable
public final class HarnessCatalog {
    public static let pi = HarnessCatalog(name: "pi")
    public static let claudeCode = HarnessCatalog(name: "claude-code")

    public private(set) var models: [PiModel] = []
    /// True once a running harness has reported its list this launch.
    @ObservationIgnored public private(set) var isFresh = false
    /// A chat has asked and the answer hasn't come yet.
    @ObservationIgnored private var requested = false
    @ObservationIgnored private let file: URL

    private init(name: String) {
        file = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Reins/catalog/\(name)-models.json")
        if let data = try? Data(contentsOf: file),
           let saved = try? JSONDecoder().decode([PiModel].self, from: data) {
            models = saved
        }
    }

    /// Whether a starting chat should ask its harness for the list. Only
    /// the first one does; the rest share the answer.
    func claimRefresh() -> Bool {
        guard !isFresh, !requested else { return false }
        requested = true
        return true
    }

    /// A request went unanswered (the process died): let another chat ask.
    func releaseClaim() {
        requested = false
    }

    func update(_ list: [PiModel]) {
        requested = false
        isFresh = true
        guard list != models else { return }
        models = list
        let file = file
        Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(list) { try? data.write(to: file, options: .atomic) }
        }
    }

    /// Sign-ins or providers changed: the next chat to start asks again.
    public func invalidate() {
        isFresh = false
        requested = false
    }
}
