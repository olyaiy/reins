import Foundation

/// Which items of one kind load: all Pi finds, none, or only these paths.
public enum Selection: Codable, Equatable, Sendable {
    case all
    case none
    case only([String])

    public func includes(_ path: String) -> Bool {
        switch self {
        case .all: true
        case .none: false
        case .only(let paths): paths.contains(path)
        }
    }

    /// Turns one item on or off, given every item there is.
    public func setting(_ path: String, _ on: Bool, among every: [String]) -> Selection {
        var chosen = every.filter(includes)
        if on { if !chosen.contains(path) { chosen.append(path) } } else { chosen.removeAll { $0 == path } }
        return Selection.normalised(chosen, among: every)
    }

    /// Turns a group of items on or off together.
    public func setting(_ group: [String], _ on: Bool, among every: [String]) -> Selection {
        var chosen = every.filter(includes)
        if on { chosen += group.filter { !chosen.contains($0) } } else { chosen.removeAll(where: group.contains) }
        return Selection.normalised(chosen, among: every)
    }

    private static func normalised(_ chosen: [String], among every: [String]) -> Selection {
        if chosen.isEmpty { return .none }
        if Set(chosen) == Set(every) { return .all }
        return .only(chosen)
    }
}

/// Everything the app feeds into Pi when it starts a chat.
/// The defaults are deliberately minimal: a one-line prompt and nothing else.
public struct AgentConfig: Codable, Equatable, Sendable {
    public var systemPrompt = "You are a useful assistant."
    /// Built-in tools that are on, by name. All of them to start with.
    public var enabledTools: Set<String> = Set(Capabilities.builtInTools)
    public var skills: Selection = .none
    /// Extension files in the agent folder. Pi's own built-in extensions
    /// (MCP and the rest) follow `mcpEnabled` instead.
    public var extensions: Selection = .none
    public var mcpEnabled = false
    /// MCP servers that are switched off, by name.
    public var disabledServers: Set<String> = []
    /// Single MCP tools that are switched off, as full tool names (`mcp__server__tool`).
    public var disabledMCPTools: Set<String> = []
    public var contextFilesEnabled = false
    /// "provider/id"; empty uses Pi's own default.
    public var defaultModel = ""
    /// Thinking level new chats start on, when the model supports it; empty
    /// keeps Pi's default.
    public var thinking = ""

    public init() {}

    // Decode field by field so settings saved by older builds still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        let base = AgentConfig()
        systemPrompt = try c.decodeIfPresent(String.self, forKey: .systemPrompt) ?? base.systemPrompt
        enabledTools = try c.decodeIfPresent(Set<String>.self, forKey: .enabledTools) ?? base.enabledTools
        let skillsOn = try legacy.decodeIfPresent(Bool.self, forKey: .skillsEnabled) ?? false
        skills = try c.decodeIfPresent(Selection.self, forKey: .skills) ?? (skillsOn ? .all : .none)
        let extensionsOn = try legacy.decodeIfPresent(Bool.self, forKey: .extensionsEnabled) ?? false
        extensions = try c.decodeIfPresent(Selection.self, forKey: .extensions) ?? (extensionsOn ? .all : .none)
        mcpEnabled = try c.decodeIfPresent(Bool.self, forKey: .mcpEnabled) ?? base.mcpEnabled
        disabledServers = try c.decodeIfPresent(Set<String>.self, forKey: .disabledServers) ?? []
        disabledMCPTools = try c.decodeIfPresent(Set<String>.self, forKey: .disabledMCPTools) ?? []
        contextFilesEnabled = try c.decodeIfPresent(Bool.self, forKey: .contextFilesEnabled) ?? base.contextFilesEnabled
        defaultModel = try c.decodeIfPresent(String.self, forKey: .defaultModel) ?? base.defaultModel
        thinking = try c.decodeIfPresent(String.self, forKey: .thinking) ?? base.thinking
    }

    private enum LegacyKeys: String, CodingKey { case skillsEnabled, extensionsEnabled }

    /// The command-line flags this configuration turns into.
    /// Extensions Reins installs to add providers, while they're in use.
    static var providerExtensions: [String] {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent/reins")
        guard FileManager.default.fileExists(atPath: folder.appending(path: "nous-models.json").path) else { return [] }
        return [folder.appending(path: "nous-portal.ts").path]
    }

    public var arguments: [String] {
        var arguments = ["--system-prompt", systemPrompt, "--no-prompt-templates", "--no-themes"]

        // Built-in tools. `--tools` keeps MCP tools, and `--no-builtin-tools`
        // (unlike `--no-tools`) leaves MCP and extension tools alone.
        let tools = Capabilities.builtInTools.filter(enabledTools.contains)
        arguments += tools.isEmpty ? ["--no-builtin-tools"] : ["--tools", tools.joined(separator: ",")]

        // Skills: discovery on for all; otherwise discovery off and each chosen
        // skill loaded by path, which Pi still honours.
        switch skills {
        case .all: break
        case .none: arguments.append("--no-skills")
        case .only(let paths):
            arguments.append("--no-skills")
            for path in paths { arguments += ["--skill", path] }
        }

        // Extensions. Turning discovery off also drops Pi's built-in MCP
        // extension, so load that one back by name when MCP is on.
        switch extensions {
        case .all: break
        case .none, .only:
            arguments.append("--no-extensions")
            if case .only(let paths) = extensions { for path in paths { arguments += ["-e", path] } }
            if mcpEnabled { arguments += ["-e", "builtin:mcp"] }
        }

        // Providers Reins adds through an extension (Nous Portal sign-in)
        // load whatever the extension choice above.
        arguments += Self.providerExtensions.flatMap { ["-e", $0] }

        if mcpEnabled {
            let excluded = disabledServers.sorted().map { "mcp__" + $0.replacingOccurrences(of: "-", with: "_") + "__*" }
                + disabledMCPTools.sorted()
            if !excluded.isEmpty { arguments += ["--exclude-tools", excluded.joined(separator: ",")] }
        } else {
            arguments.append("--no-mcp")
        }

        if !contextFilesEnabled { arguments.append("--no-context-files") }
        if !defaultModel.isEmpty { arguments += ["--model", defaultModel] }
        return arguments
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
