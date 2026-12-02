import Foundation
import PiKit

/// A small record of which chats have work under way, kept on disk.
///
/// Pi saves each step to the chat's file as it finishes, so a quit loses at
/// most the step in progress. What was lost is the knowledge that the work
/// wasn't done. This keeps it: an entry is written when a run starts and
/// removed when it settles, so whatever is left at launch was cut off, by
/// a quit, a crash or a forced restart.
@MainActor
final class RunJournal {
    static let shared = RunJournal()

    struct Entry: Codable {
        var started: Date
        /// Set when Reins quits cleanly in the middle of the run.
        var interrupted: Date?
    }

    private var entries: [String: Entry] = [:]
    /// Set once Reins starts quitting: runs stopped on the way out still
    /// count as cut off.
    private var frozen = false

    private static var file: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Reins/running.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.file),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            entries = saved
        }
    }

    /// Keeps the record in step with a chat that started or stopped.
    func update(_ chat: ChatSession) {
        guard !frozen, let path = chat.sessionFile else { return }
        if chat.isRunning {
            if entries[path] == nil { entries[path] = Entry(started: .now) } else { return }
        } else {
            guard entries.removeValue(forKey: path) != nil else { return }
        }
        save()
    }

    /// Reins is quitting with work under way.
    func markInterrupted() {
        guard !entries.isEmpty else { return }
        frozen = true
        let now = Date()
        for key in entries.keys { entries[key]?.interrupted = now }
        save()
    }

    /// The runs cut off last time, with when they stopped. Clears the record.
    func takeInterrupted() -> [(path: String, stoppedAt: Date)] {
        let taken = entries.map { path, entry -> (String, Date) in
            // After a crash there's no quit time; the file's last write is
            // when the work last made progress.
            let written = (try? FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date) ?? entry.started
            return (path, entry.interrupted ?? written)
        }
        entries = [:]
        save()
        return taken
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: Self.file, options: .atomic)
    }
}
