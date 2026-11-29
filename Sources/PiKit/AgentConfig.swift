import Foundation

/// Everything the app feeds into the harness when it starts a chat.
/// The defaults are deliberately minimal: a one-line prompt and nothing else.
public struct AgentConfig: Codable, Equatable, Sendable {
    public static let builtInTools = ["read", "bash", "edit", "write"]

    public var systemPrompt = "You are a useful assistant."
    public var enabledTools: Set<String> = []
    public var skillsEnabled = false
    public var extensionsEnabled = false
    public var mcpEnabled = false
    public var contextFilesEnabled = false
    /// "provider/id"; empty uses the harness's own default.
    public var defaultModel = ""
    /// Thinking level new chats start on, when the model supports it; empty
    /// keeps the harness's default.
    public var thinking = ""

    public init() {}

    // Decode field by field so settings saved by older builds still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let base = AgentConfig()
        systemPrompt = try c.decodeIfPresent(String.self, forKey: .systemPrompt) ?? base.systemPrompt
        enabledTools = try c.decodeIfPresent(Set<String>.self, forKey: .enabledTools) ?? base.enabledTools
        skillsEnabled = try c.decodeIfPresent(Bool.self, forKey: .skillsEnabled) ?? base.skillsEnabled
        extensionsEnabled = try c.decodeIfPresent(Bool.self, forKey: .extensionsEnabled) ?? base.extensionsEnabled
        mcpEnabled = try c.decodeIfPresent(Bool.self, forKey: .mcpEnabled) ?? base.mcpEnabled
        contextFilesEnabled = try c.decodeIfPresent(Bool.self, forKey: .contextFilesEnabled) ?? base.contextFilesEnabled
        defaultModel = try c.decodeIfPresent(String.self, forKey: .defaultModel) ?? base.defaultModel
        thinking = try c.decodeIfPresent(String.self, forKey: .thinking) ?? base.thinking
    }

    /// The command-line flags this configuration turns into.
    public var arguments: [String] {
        var arguments = ["--system-prompt", systemPrompt, "--no-prompt-templates", "--no-themes"]
        let tools = Self.builtInTools.filter(enabledTools.contains)
        arguments += tools.isEmpty ? ["--no-tools"] : ["--tools", tools.joined(separator: ",")]
        if !skillsEnabled { arguments.append("--no-skills") }
        if !extensionsEnabled { arguments.append("--no-extensions") }
        if !mcpEnabled { arguments.append("--no-mcp") }
        if !contextFilesEnabled { arguments.append("--no-context-files") }
        if !defaultModel.isEmpty { arguments += ["--model", defaultModel] }
        return arguments
    }
}

/// A resource found in the harness's install folder.
public struct InstalledResource: Identifiable, Sendable {
    public var name: String
    public var detail: String
    public var id: String { name }
}

/// Read-only views of what is installed on disk and what a chat really sent.
public enum HarnessInstall {
    static var agentDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent")
    }

    public static func skills() -> [InstalledResource] {
        entries(in: "skills").map { url in
            let manifest = try? String(contentsOf: url.appending(path: "SKILL.md"), encoding: .utf8)
            let lines = (manifest ?? "").split(separator: "\n").map(String.init)
            var description: String?
            if let index = lines.firstIndex(where: { $0.hasPrefix("description:") }) {
                let inline = lines[index].dropFirst("description:".count).trimmingCharacters(in: .whitespaces)
                if [">", "|", ">-", "|-"].contains(inline) {
                    // YAML block scalar: the text is on the indented lines that follow.
                    description = lines[(index + 1)...]
                        .prefix { $0.hasPrefix(" ") }
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .joined(separator: " ")
                } else {
                    description = inline
                }
            }
            return InstalledResource(name: url.lastPathComponent, detail: description ?? "")
        }
    }

    public static func extensions() -> [InstalledResource] {
        entries(in: "extensions").map { InstalledResource(name: $0.lastPathComponent, detail: "") }
    }

    public static func mcpServers() -> [InstalledResource] {
        guard let data = try? Data(contentsOf: agentDirectory.appending(path: "mcp.json")),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let servers = root["mcpServers"] as? [String: Any]
        else { return [] }
        return servers.keys.sorted().map { name in
            let server = servers[name] as? [String: Any]
            let detail = (server?["url"] as? String) ?? (server?["command"] as? String) ?? ""
            return InstalledResource(name: name, detail: detail)
        }
    }

    private static func entries(in folder: String) -> [URL] {
        let urls = try? FileManager.default.contentsOfDirectory(
            at: agentDirectory.appending(path: folder),
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )
        return (urls ?? []).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}

/// The prompt and tool list a session actually declared to the model,
/// replayed from the system messages in its session file.
public struct SentPayload: Sendable {
    public var sections: [(name: String, text: String)] = []
    public var tools: [String] = []

    public static func read(sessionFile: String) -> SentPayload? {
        guard let contents = try? String(contentsOfFile: sessionFile, encoding: .utf8) else { return nil }
        var sections: [String: String] = [:]
        var tools: [String] = []
        var found = false

        for line in contents.split(separator: "\n") where line.contains("\"role\":\"system\"") {
            guard let entry = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let message = entry["message"] as? [String: Any],
                  message["role"] as? String == "system"
            else { continue }
            found = true
            if let content = message["content"] as? String, !content.isEmpty {
                sections["prompt"] = content
            }
            for (name, value) in message["sections"] as? [String: Any] ?? [:] {
                sections[name] = value as? String  // null removes the section
            }
            for tool in message["toolsAdded"] as? [[String: Any]] ?? [] {
                if let name = tool["name"] as? String, !tools.contains(name) { tools.append(name) }
            }
            for tool in message["toolsRemoved"] as? [[String: Any]] ?? [] {
                tools.removeAll { $0 == tool["name"] as? String }
            }
        }
        guard found else { return nil }

        let order = sections.keys.sorted { ($0 == "preamble" ? "" : $0) < ($1 == "preamble" ? "" : $1) }
        return SentPayload(sections: order.map { ($0, sections[$0] ?? "") }, tools: tools)
    }
}
