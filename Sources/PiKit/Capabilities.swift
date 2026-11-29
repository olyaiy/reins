import Foundation

/// What Pi can load, read from Pi itself: its built-in tools, the MCP
/// servers in mcp.json with their tools, every skill it discovers, and the
/// extension files in the agent folder.
public struct Capabilities: Sendable {
    public struct MCPServer: Sendable, Identifiable {
        public var name: String
        public var description: String
        /// The command or URL Pi starts it with.
        public var source: String
        /// "connected", "failed" and so on, as Pi reports it.
        public var state: String
        /// "direct" sends the tools with every message; "deferred" loads them when needed.
        public var exposure: String
        public var tools: [Tool]
        public var id: String { name }

        public struct Tool: Sendable, Identifiable {
            public var name: String
            public var exposure: String
            public var id: String { name }
        }

        /// The prefix Pi gives this server's tools, such as `mcp__aside_computer__`.
        public var toolPrefix: String { "mcp__" + name.replacingOccurrences(of: "-", with: "_") + "__" }
    }

    public struct Skill: Sendable, Identifiable {
        public var name: String
        public var description: String
        /// The skill's folder (the one holding SKILL.md).
        public var path: String
        /// The folder it was discovered in, such as ~/.agents/skills.
        public var root: String
        /// False when the folder is there but Pi skipped it, usually because
        /// SKILL.md is malformed.
        public var loads: Bool
        public var id: String { path }
    }

    public struct Extension: Sendable, Identifiable {
        public var name: String
        public var summary: String
        public var path: String
        public var id: String { path }
    }

    public static let builtInTools = ["read", "edit", "write", "bash", "grep", "find", "ls"]

    public var mcpServers: [MCPServer] = []
    public var skills: [Skill] = []
    public var extensions: [Extension] = []
    public var mcpError: String?

    public init() {}

    /// Skill folders grouped by where Pi found them, in a stable order.
    public var skillRoots: [String] {
        var roots: [String] = []
        for skill in skills where !roots.contains(skill.root) { roots.append(skill.root) }
        return roots
    }

    // MARK: Loading

    static var agentDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent")
    }

    /// Asks Pi for everything. MCP servers have to connect to list their
    /// tools, so this takes a few seconds; call it off the main thread.
    public static func load(executablePath: String = "") async -> Capabilities {
        guard let pi = PiProcess.locate(override: executablePath) else { return Capabilities() }
        async let servers = loadMCP(pi)
        async let skills = loadSkills(pi)
        var result = Capabilities()
        (result.mcpServers, result.mcpError) = await servers
        result.skills = await skills
        result.extensions = loadExtensions()
        return result
    }

    private static func loadMCP(_ pi: URL) async -> ([MCPServer], String?) {
        guard let output = await run(pi, ["mcp", "list", "--json"], timeout: 30),
              let root = try? JSONSerialization.jsonObject(with: output) as? [String: Any],
              let servers = root["servers"] as? [[String: Any]]
        else { return ([], "Pi didn't list its MCP servers.") }
        let descriptions = mcpDescriptions()
        let list = servers.compactMap { server -> MCPServer? in
            guard let name = server["name"] as? String else { return nil }
            let exposure = server["exposure"] as? String ?? "direct"
            let overrides = server["toolExposure"] as? [String: String] ?? [:]
            let tools = (server["tools"] as? [String] ?? []).map {
                MCPServer.Tool(name: $0, exposure: overrides[$0] ?? exposure)
            }
            return MCPServer(
                name: name,
                description: descriptions[name] ?? "",
                source: server["source"] as? String ?? "",
                state: server["state"] as? String ?? "",
                exposure: exposure,
                tools: tools
            )
        }
        let errors = (root["errors"] as? [Any])?.isEmpty == false ? "Some MCP servers reported errors." : nil
        return (list, errors)
    }

    private static func mcpDescriptions() -> [String: String] {
        guard let data = try? Data(contentsOf: agentDirectory.appending(path: "mcp.json")),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let servers = root["mcpServers"] as? [String: [String: Any]]
        else { return [:] }
        return servers.compactMapValues { $0["description"] as? String }
    }

    /// Starts Pi with skill discovery on and nothing else, and asks for its
    /// commands: every loaded skill registers one, with its path.
    private static func loadSkills(_ pi: URL) async -> [Skill] {
        let flags = ["--mode", "rpc", "--offline", "--no-extensions", "--no-mcp", "--no-context-files",
                     "--no-prompt-templates", "--no-themes", "--no-builtin-tools", "--no-session"]
        let request = Data(#"{"type":"get_commands","id":"skills"}"#.utf8) + [0x0A]
        var loaded: [Skill] = []
        if let output = await run(pi, flags, input: request, until: #""command":"get_commands""#, timeout: 20) {
            for line in output.split(separator: 0x0A) {
                guard let entry = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                      entry["command"] as? String == "get_commands",
                      let commands = (entry["data"] as? [String: Any])?["commands"] as? [[String: Any]]
                else { continue }
                for command in commands where command["source"] as? String == "skill" {
                    let file = (command["sourceInfo"] as? [String: Any])?["path"] as? String ?? ""
                    let folder = (file as NSString).deletingLastPathComponent
                    let name = (command["name"] as? String ?? "").replacingOccurrences(of: "skill:", with: "")
                    loaded.append(Skill(
                        name: name,
                        description: command["description"] as? String ?? "",
                        path: folder,
                        root: (folder as NSString).deletingLastPathComponent,
                        loads: true
                    ))
                }
            }
        }
        // Folders Pi looks in but skipped: show them, marked as not loading.
        let home = FileManager.default.homeDirectoryForCurrentUser
        let known = Set(loaded.map(\.path))
        for root in [agentDirectory.appending(path: "skills"), home.appending(path: ".agents/skills")] {
            let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
            for folder in folders where !known.contains(folder.path)
                && FileManager.default.fileExists(atPath: folder.appending(path: "SKILL.md").path) {
                loaded.append(Skill(name: folder.lastPathComponent, description: "", path: folder.path, root: root.path, loads: false))
            }
        }
        return loaded.sorted { ($0.root, $0.name) < ($1.root, $1.name) }
    }

    private static func loadExtensions() -> [Extension] {
        let folder = agentDirectory.appending(path: "extensions")
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return files.filter { ["ts", "js", "mjs", ""].contains($0.pathExtension) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                Extension(name: url.deletingPathExtension().lastPathComponent, summary: summary(of: url), path: url.path)
            }
    }

    /// The first sentence of the file's leading doc comment.
    private static func summary(of url: URL) -> String {
        guard let text = try? String(contentsOf: url, encoding: .utf8), text.hasPrefix("/**"),
              let comment = text.dropFirst(3).components(separatedBy: "*/").first
        else { return "" }
        let lines = comment.components(separatedBy: "\n").map {
            $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "* "))
        }
        // The first paragraph, then its first sentence.
        let paragraph = lines.drop { $0.isEmpty }.prefix { !$0.isEmpty }.joined(separator: " ")
        guard let sentence = paragraph.components(separatedBy: ". ").first, !sentence.isEmpty else { return "" }
        return sentence.hasSuffix(".") ? sentence : sentence + "."
    }

    // MARK: Process

    /// Runs Pi and returns its stdout. With `until`, stops as soon as a line
    /// containing that text has fully arrived, for long-lived modes like RPC.
    private static func run(_ executable: URL, _ arguments: [String], input: Data? = nil, until marker: String? = nil, timeout: TimeInterval) async -> Data? {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
            let stdout = Pipe(), stdin = Pipe()
            process.standardOutput = stdout
            process.standardInput = stdin
            process.standardError = FileHandle.nullDevice

            let box = OutputBox(continuation: continuation)
            stdout.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                if chunk.isEmpty {
                    handle.readabilityHandler = nil
                    box.finish()
                    return
                }
                box.append(chunk)
                if let marker, box.contains(marker) {
                    handle.readabilityHandler = nil
                    process.terminate()
                    box.finish()
                }
            }
            do { try process.run() } catch { box.finish(failed: true); return }
            if let input { try? stdin.fileHandleForWriting.write(contentsOf: input) }
            if marker == nil { try? stdin.fileHandleForWriting.close() }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                if process.isRunning { process.terminate() }
                box.finish()
            }
        }
    }
}

/// Collects a child's output and resumes the waiting task exactly once.
private final class OutputBox: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()
    private var continuation: CheckedContinuation<Data?, Never>?

    init(continuation: CheckedContinuation<Data?, Never>) { self.continuation = continuation }

    func append(_ chunk: Data) { lock.withLock { data.append(chunk) } }

    /// True once a whole line containing the marker has arrived.
    func contains(_ marker: String) -> Bool {
        lock.withLock {
            guard let found = data.range(of: Data(marker.utf8)) else { return false }
            return data[found.upperBound...].contains(0x0A)
        }
    }

    func finish(failed: Bool = false) {
        let resume: CheckedContinuation<Data?, Never>? = lock.withLock {
            defer { continuation = nil }
            return continuation
        }
        resume?.resume(returning: failed ? nil : lock.withLock { data })
    }
}
