import Foundation

/// A chat Pi saved to disk: from this app, an earlier launch, or the terminal.
struct SavedSession: Identifiable, Hashable, Sendable {
    let path: String
    let title: String
    let workingDirectory: String?
    let modified: Date
    var id: String { path }
}

/// Reads Pi's session folder. Each session is a JSONL file; the title is
/// its saved name if it has one, otherwise its first message.
enum SavedSessions {
    static var root: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent/sessions")
    }

    /// Newest first, across every working folder.
    static func load(limit: Int = 200) -> [SavedSession] {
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
        files.sort { $0.1 > $1.1 }
        return files.prefix(limit).compactMap { read($0.0, modified: $0.1) }
    }

    /// One saved chat by path, for reopening it after a restart.
    static func session(at path: String) -> SavedSession? {
        let url = URL(fileURLWithPath: path)
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .now
        return read(url, modified: modified)
    }

    private static func read(_ file: URL, modified: Date) -> SavedSession? {
        guard let contents = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        var cwd: String?
        var name: String?
        var firstMessage: String?
        for line in contents.split(separator: "\n") {
            // Skip big lines (images, long replies) without parsing them.
            guard line.count < 20_000,
                  let entry = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
            else { continue }
            switch entry["type"] as? String {
            case "session":
                cwd = entry["cwd"] as? String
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
        guard let title = name ?? firstMessage, !title.isEmpty else { return nil }
        let oneLine = title.split(whereSeparator: \.isNewline).first.map(String.init) ?? title
        return SavedSession(
            path: file.path,
            title: String(oneLine.prefix(60)),
            workingDirectory: cwd,
            modified: modified
        )
    }
}
