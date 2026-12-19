import PiKit
import Foundation

/// A chat Pi saved to disk: from this app, an earlier launch, or the terminal.
struct SavedSession: Identifiable, Hashable, Sendable, Codable {
    let path: String
    let title: String
    let workingDirectory: String?
    let modified: Date
    /// When a message was last sent in it. Opening, renaming or switching
    /// models rewrites the file, so its modified date says nothing about use;
    /// this is what the sidebar sorts by.
    let active: Date
    /// Which harness saved it; nil (from older indexes) means Pi.
    var harnessID: String? = nil
    var id: String { path }
    var harness: Harness { harnessID.flatMap(Harness.init(rawValue:)) ?? .pi }
}

/// Reads Pi's session folder. Each session is a JSONL file; the title is
/// its saved name if it has one, otherwise its first message.
enum SavedSessions {
    static var root: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent/sessions")
    }

    /// Newest first, across every working folder.
    static func load(limit: Int = 200) -> [SavedSession] {
        loadIndex()
        let sessions = files(limit: limit).compactMap { cached($0.0, modified: $0.1) }
        saveIndex()
        return sessions
    }

    // MARK: Other harnesses

    /// Chats Reins ran on harnesses other than Pi, by session file. Their
    /// folders hold every session made with them, from the terminal too;
    /// only these are Reins chats.
    private static var otherHarnessFile: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Reins/harness-chats.json")
    }
    private nonisolated(unsafe) static var otherHarness: [String: String]?
    private static let otherLock = NSLock()

    private static func otherHarnessChats() -> [String: String] {
        otherLock.lock()
        defer { otherLock.unlock() }
        if let otherHarness { return otherHarness }
        let loaded = (try? Data(contentsOf: otherHarnessFile)).flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        otherHarness = loaded
        return loaded
    }

    static func remember(_ file: String, harness: Harness) {
        var chats = otherHarnessChats()
        guard chats[file] != harness.rawValue else { return }
        chats[file] = harness.rawValue
        otherLock.lock()
        otherHarness = chats
        otherLock.unlock()
        let url = otherHarnessFile
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(chats) { try? data.write(to: url, options: .atomic) }
    }

    static func harness(of file: String) -> Harness {
        otherHarnessChats()[file].flatMap(Harness.init(rawValue:)) ?? .pi
    }

    /// Session files and their modified dates, newest first.
    private static func files(limit: Int) -> [(URL, Date)] {
        let fileManager = FileManager.default
        let folders = (try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var files: [(URL, Date)] = []
        for folder in folders {
            let entries = (try? fileManager.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.contentModificationDateKey]
            )) ?? []
            for file in entries where file.pathExtension == "jsonl" {
                let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                files.append((file, date))
            }
        }
        for path in otherHarnessChats().keys {
            let file = URL(fileURLWithPath: path)
            guard let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { continue }
            files.append((file, date))
        }
        files.sort { $0.1 > $1.1 }
        return Array(files.prefix(limit))
    }

    /// Files are read again only when they change, so refreshing the list
    /// after every reply costs a directory listing, not a read of every chat.
    /// The index is kept on disk too, so a launch doesn't read them all.
    private final class Cache: @unchecked Sendable {
        let lock = NSLock()
        var entries: [String: Entry] = [:]
        var loadedFromDisk = false
        var dirty = false
    }
    private struct Entry: Codable {
        var modified: Date
        var size: Int
        var session: SavedSession?
    }
    private static let cache = Cache()

    /// Renamed when what's read from a file changes, so old entries are read again.
    private static var indexFile: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Reins/session-index-2.json")
    }

    private static func loadIndex() {
        cache.lock.lock()
        defer { cache.lock.unlock() }
        guard !cache.loadedFromDisk else { return }
        cache.loadedFromDisk = true
        if let data = try? Data(contentsOf: indexFile),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            cache.entries.merge(saved) { current, _ in current }
        }
    }

    private static func saveIndex() {
        cache.lock.lock()
        guard cache.dirty else { cache.lock.unlock(); return }
        cache.dirty = false
        let entries = cache.entries
        cache.lock.unlock()
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? FileManager.default.createDirectory(at: indexFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: indexFile, options: .atomic)
    }

    /// Forgets the in-memory copy, as a fresh launch would. For measuring.
    static func forgetMemoryCache() {
        cache.lock.lock()
        cache.entries = [:]
        cache.loadedFromDisk = false
        cache.lock.unlock()
    }

    /// Every chat read from its file, ignoring the index. For measuring.
    static func loadUncached(limit: Int = 200) -> [SavedSession] {
        files(limit: limit).compactMap { read($0.0, modified: $0.1) }
    }

    private static func cached(_ file: URL, modified: Date) -> SavedSession? {
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        cache.lock.lock()
        let hit = cache.entries[file.path]
        cache.lock.unlock()
        if let hit, hit.modified == modified, hit.size == size { return hit.session }
        let session = read(file, modified: modified)
        cache.lock.lock()
        cache.entries[file.path] = Entry(modified: modified, size: size, session: session)
        cache.dirty = true
        cache.lock.unlock()
        return session
    }

    /// One saved chat by path, for reopening it at launch. Comes from the
    /// index when the file hasn't changed since it was last read, instead of
    /// reading what can be megabytes of chat.
    static func session(at path: String) -> SavedSession? {
        let url = URL(fileURLWithPath: path)
        guard let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        else { return nil }
        loadIndex()
        return cached(url, modified: modified)
    }

    private static func read(_ file: URL, modified: Date) -> SavedSession? {
        let harness = harness(of: file.path)
        if harness == .claudeCode { return readClaudeCode(file, modified: modified) }
        guard let contents = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        var cwd: String?
        var name: String?
        var firstMessage: String?
        var started: Date?
        var lastSent: Date?
        for line in contents.split(separator: "\n") {
            // A message you sent: note when. Big lines (images) are only
            // searched, not parsed.
            if line.contains("\"role\":\"user\""), let time = timestamp(in: line) { lastSent = time }
            // Skip big lines (images, long replies) without parsing them,
            // except the first message you sent, which names the chat even
            // when it carries an image.
            let firstSent = firstMessage == nil && line.contains("\"role\":\"user\"")
            guard line.count < 20_000 || firstSent,
                  let entry = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
            else { continue }
            switch entry["type"] as? String {
            case "session":
                cwd = entry["cwd"] as? String
                started = (entry["timestamp"] as? String).flatMap(parseDate)
            case "session_info":
                name = entry["name"] as? String
            case "message" where firstMessage == nil:
                guard let message = entry["message"] as? [String: Any], message["role"] as? String == "user" else { break }
                if let text = message["content"] as? String {
                    firstMessage = text
                } else if let blocks = message["content"] as? [[String: Any]] {
                    let text = blocks.compactMap { $0["text"] as? String }.joined()
                    firstMessage = text.isEmpty && blocks.contains { $0["type"] as? String == "image" } ? "Image" : text
                }
            default:
                break
            }
        }
        // A first message that ran a skill is titled by its words.
        if let first = firstMessage {
            let collapsed = PiCommand.collapsingSkill(first)
            firstMessage = PiCommand.leading(collapsed).map { $0.rest.isEmpty ? $0.command : $0.rest } ?? collapsed
        }
        guard let title = name ?? firstMessage, !title.isEmpty else { return nil }
        let oneLine = title.split(whereSeparator: \.isNewline).first.map(String.init) ?? title
        return SavedSession(
            path: file.path,
            title: String(oneLine.prefix(60)),
            workingDirectory: cwd,
            modified: modified,
            active: lastSent ?? started ?? modified
        )
    }

    /// A Claude Code session: titled by its first message you wrote.
    private static func readClaudeCode(_ file: URL, modified: Date) -> SavedSession? {
        guard let contents = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        var cwd: String?
        var firstMessage: String?
        var started: Date?
        var lastSent: Date?
        for line in contents.split(separator: "\n") where line.contains("\"type\":\"user\"") {
            guard !line.contains("\"tool_result\""), !line.contains("\"isMeta\":true"), !line.contains("\"isSidechain\":true"),
                  let entry = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let message = entry["message"] as? [String: Any]
            else { continue }
            let time = (entry["timestamp"] as? String).flatMap(parseDate)
            started = started ?? time
            lastSent = time ?? lastSent
            cwd = cwd ?? entry["cwd"] as? String
            if firstMessage == nil {
                let text = (message["content"] as? String)
                    ?? (message["content"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined()
                if let text, !text.isEmpty, !text.hasPrefix("<") { firstMessage = text }
            }
        }
        guard let title = firstMessage else { return nil }
        let oneLine = title.split(whereSeparator: \.isNewline).first.map(String.init) ?? title
        return SavedSession(path: file.path, title: String(oneLine.prefix(60)), workingDirectory: cwd,
                            modified: modified, active: lastSent ?? started ?? modified, harnessID: Harness.claudeCode.rawValue)
    }

    /// The entry's own `"timestamp":"…"`, the first one on the line.
    private static func timestamp(in line: Substring) -> Date? {
        guard let start = line.range(of: "\"timestamp\":\"") else { return nil }
        let rest = line[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        return parseDate(String(rest[..<end]))
    }

    private nonisolated(unsafe) static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let parseLock = NSLock()

    private static func parseDate(_ text: String) -> Date? {
        parseLock.lock()
        defer { parseLock.unlock() }
        return isoFormatter.date(from: text)
    }
}
