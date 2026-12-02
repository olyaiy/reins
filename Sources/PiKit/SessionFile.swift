import Foundation

/// Reads a chat's history straight from the session file Pi writes.
///
/// Opening a saved chat used to start Pi (a Node process) and ask it for the
/// messages, so the transcript waited on Pi's startup. The file is the same
/// history, so the transcript can be shown at once while Pi starts beside it.
public enum SessionFile {
    /// The messages on the chat's current branch, oldest first.
    ///
    /// Pi's session file is an append-only tree: each entry names its
    /// parent, and editing an earlier message branches off. The current
    /// branch is the chain of parents from the last entry written.
    public static func history(at path: String) -> [HistoryMessage] {
        guard let data = FileManager.default.contents(atPath: path) else { return [] }
        var entries: [String: [String: Any]] = [:]
        var parents: [String: String] = [:]
        var leaf: String?
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            var start = 0
            let count = raw.count
            for index in 0...count where index == count || raw[index] == 0x0A {
                defer { start = index + 1 }
                guard index > start else { continue }
                let line = Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: base + start), count: index - start, deallocator: .none)
                guard let entry = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                      let id = entry["id"] as? String
                else { continue }
                leaf = id
                if let parent = entry["parentId"] as? String { parents[id] = parent }
                if entry["type"] as? String == "message" { entries[id] = entry["message"] as? [String: Any] }
            }
        }
        var chain: [String] = []
        var cursor = leaf
        var seen = Set<String>()
        while let id = cursor, seen.insert(id).inserted {
            chain.append(id)
            cursor = parents[id]
        }
        return chain.reversed().compactMap { entries[$0].flatMap(HistoryMessage.init) }
    }
}
