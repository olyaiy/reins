import Foundation

/// Claude Code, driven through its stream-json mode, translated to and from
/// Pi's RPC shape so a chat can't tell the difference.
///
/// It runs the person's own install: their sign-in, settings, permission
/// mode, skills, MCP servers, hooks and CLAUDE.md all apply. Reins passes
/// only the model and, when resuming, the session.
public final class ClaudeCodeProcess: AgentProcess, @unchecked Sendable {
    public let signals: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    private let process = Process()
    private let stdin = Pipe()
    private let stdout = Pipe()
    private let writeQueue = DispatchQueue(label: "reins.claude.stdin")
    private let workingDirectory: URL

    /// Everything below is shared between the reading thread and callers.
    private let lock = NSLock()
    private var pending: [PiEvent] = []
    private var ready = false
    /// Pi commands that need the start-up answer, held until it comes.
    private var waiting: [[String: Any]] = []
    private var models: [PiModel] = []
    private var effortLevels: [String: [String]] = [:]
    private var commands: [PiCommand] = []
    private var currentModel: PiModel?
    private var effort = ""
    private var sessionID: String?
    private var sessionFile: String?
    private var running = false
    /// Messages sent mid-reply, which Claude Code runs after it.
    private var queued: [String] = []
    private var replyText = ""
    private var blockKinds: [Int: String] = [:]
    private var requestCount = 0
    private var requests: [String: (command: String, value: String)] = [:]

    public init(options: PiProcess.Options) throws {
        guard let executable = Harness.claudeCode.executable else {
            throw LaunchError.notInstalled
        }
        (signals, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        workingDirectory = options.workingDirectory

        var arguments = ["-p", "--input-format", "stream-json", "--output-format", "stream-json",
                         "--verbose", "--include-partial-messages"]
        if !options.agent.defaultModel.isEmpty {
            arguments += ["--model", Self.modelValue(options.agent.defaultModel)]
        }
        if let file = options.sessionFile ?? options.forkFile {
            sessionFile = options.sessionFile
            arguments += ["--resume", URL(fileURLWithPath: file).deletingPathExtension().lastPathComponent]
            if options.forkFile != nil { arguments.append("--fork-session") }
        }
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = options.workingDirectory
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice

        let splitter = LineSplitter()
        stdout.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            guard let self else { return }
            for line in splitter.feed(chunk) {
                guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
                self.receive(object)
            }
            self.flush()
        }
        process.terminationHandler = { [weak self] process in
            guard let self else { return }
            self.lock.lock()
            self.pending.append(.exited(code: process.terminationStatus))
            self.lock.unlock()
            self.continuation.yield()
            self.continuation.finish()
        }
        try process.run()
        write(["type": "control_request", "request_id": "init", "request": ["subtype": "initialize"]])
        write(["type": "control_request", "request_id": "settings", "request": ["subtype": "get_settings"]])
    }

    public enum LaunchError: Error, LocalizedError {
        case notInstalled
        public var errorDescription: String? { "Could not find Claude Code. Install it, then try again." }
    }

    public func drain() -> [PiEvent] {
        lock.lock()
        defer { lock.unlock() }
        let taken = pending
        pending = []
        return taken
    }

    public func shutdown() {
        let handle = stdin.fileHandleForWriting
        writeQueue.async { try? handle.close() }
    }

    // MARK: Pi commands in

    public func send(_ command: [String: Any]) {
        lock.lock()
        defer { lock.unlock(); flush() }
        guard let type = command["type"] as? String else { return }
        switch type {
        case "get_state", "get_available_models", "get_commands", "get_available_thinking_levels":
            if ready { answer(command) } else { waiting.append(command) }

        case "prompt":
            let text = command["message"] as? String ?? ""
            var content: [[String: Any]] = [["type": "text", "text": Self.claudeCommand(text)]]
            for image in command["images"] as? [[String: Any]] ?? [] {
                content.append(["type": "image", "source": [
                    "type": "base64", "media_type": image["mimeType"] as? String ?? "image/png", "data": image["data"] as? String ?? "",
                ]])
            }
            if running { queued.append(text) } else { running = true }
            write(["type": "user", "message": ["role": "user", "content": content]])

        case "abort":
            queued.removeAll()
            control("interrupt", [:], for: "abort")

        case "set_model":
            let id = command["modelId"] as? String ?? ""
            control("set_model", ["model": id], for: "set_model", value: id)

        case "set_thinking_level":
            let level = command["level"] as? String ?? ""
            control("apply_flag_settings", ["settings": ["effortLevel": level]], for: "set_thinking_level", value: level)

        case "get_messages":
            let history = sessionFile.map(Self.history(at:)) ?? []
            respond("get_messages", payload: .history(history))

        case "get_fork_messages", "fork":
            respond(type, success: false, error: "Editing a sent message isn't available in Claude Code yet.")

        case "clear_queue":
            queued.removeAll()
            respond(type)

        default:
            // Naming, compaction and retry are Claude Code's own business.
            respond(type)
        }
    }

    /// Answers a question about the session. Called with the lock held.
    private func answer(_ command: [String: Any]) {
        switch command["type"] as? String {
        case "get_state":
            respond("get_state", payload: .state(SessionState(
                model: currentModel, thinkingLevel: effort, sessionFile: sessionFile, sessionName: nil, autoCompaction: true)))
        case "get_available_models":
            respond("get_available_models", payload: .models(models))
        case "get_commands":
            respond("get_commands", payload: .commands(commands))
        case "get_available_thinking_levels":
            respond("get_available_thinking_levels", payload: .thinkingLevels(currentModel.flatMap { effortLevels[$0.modelID] } ?? []))
        default:
            break
        }
    }

    // MARK: Claude Code out

    /// Turns one record into Pi events. Called on the reading thread.
    private func receive(_ object: [String: Any]) {
        lock.lock()
        defer { lock.unlock() }
        switch object["type"] as? String {
        case "control_response":
            guard let response = object["response"] as? [String: Any],
                  let id = response["request_id"] as? String
            else { return }
            let success = response["subtype"] as? String == "success"
            let body = response["response"] as? [String: Any] ?? [:]
            switch id {
            case "init":
                started(body)
            case "settings":
                let effective = body["effective"] as? [String: Any] ?? [:]
                if let level = effective["effortLevel"] as? String { effort = level }
            default:
                guard let request = requests.removeValue(forKey: id) else { return }
                let error = response["error"] as? String
                switch request.command {
                case "set_model":
                    let resolved = body["model"] as? String ?? request.value
                    if success, let model = model(resolved) {
                        currentModel = model
                        respond("set_model", payload: .model(model))
                    } else {
                        respond("set_model", success: false, error: error ?? "Couldn't switch to that model.")
                    }
                case "set_thinking_level":
                    if success {
                        effort = request.value
                        pending.append(.thinkingLevelChanged(request.value))
                    }
                default:
                    break
                }
            }

        case "system":
            guard object["subtype"] as? String == "init" else { return }
            sessionID = object["session_id"] as? String
            if let resolved = object["model"] as? String, let model = model(resolved) { currentModel = model }

        case "stream_event":
            guard let event = object["event"] as? [String: Any] else { return }
            streamed(event)

        case "assistant":
            // The finished message: tool calls arrive here with their arguments.
            let blocks = (object["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            for block in blocks where block["type"] as? String == "tool_use" {
                pending.append(.toolStart(id: block["id"] as? String ?? "", name: block["name"] as? String ?? "tool",
                                          arguments: WorkStep.arguments(block["input"])))
            }

        case "user":
            let blocks = (object["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            for block in blocks where block["type"] as? String == "tool_result" {
                pending.append(.toolEnd(id: block["tool_use_id"] as? String ?? "", output: WorkStep.output(block),
                                        isError: block["is_error"] as? Bool ?? false, duration: nil))
            }

        case "result":
            if object["is_error"] as? Bool == true || object["subtype"] as? String != "success" {
                let message = object["result"] as? String
                    ?? (object["errors"] as? [String])?.joined(separator: "\n")
                    ?? "The reply failed."
                pending.append(.assistantMessage(text: "", stopReason: "error", error: message))
            }
            if sessionFile == nil, let id = sessionID { sessionFile = Self.sessionFile(id: id) }
            pending.append(.response(command: "get_state", success: true, error: nil, payload: .state(SessionState(
                model: currentModel, thinkingLevel: effort, sessionFile: sessionFile, sessionName: nil, autoCompaction: true))))
            if queued.isEmpty {
                running = false
                pending.append(.agentSettled(aborted: object["subtype"] as? String == "error_during_execution"))
            } else {
                replyStartedAfterResult = true
            }

        default:
            break
        }
    }

    private func streamed(_ event: [String: Any]) {
        switch event["type"] as? String {
        case "message_start":
            replyText = ""
            blockKinds = [:]
            // After a finished reply with messages waiting: Claude Code has
            // taken the next one.
            if replyStartedAfterResult, !queued.isEmpty {
                pending.append(.userMessage(text: queued.removeFirst()))
            }
            replyStartedAfterResult = false
        case "content_block_start":
            let block = event["content_block"] as? [String: Any] ?? [:]
            let kind = block["type"] as? String ?? ""
            blockKinds[event["index"] as? Int ?? -1] = kind
            switch kind {
            case "thinking": pending.append(.thinkingStart)
            case "tool_use": pending.append(.toolCallStart(id: block["id"] as? String ?? "", name: block["name"] as? String ?? "tool"))
            default: break
            }
        case "content_block_delta":
            let delta = event["delta"] as? [String: Any] ?? [:]
            switch delta["type"] as? String {
            case "text_delta":
                let text = delta["text"] as? String ?? ""
                replyText += text
                pending.append(.textDelta(text))
            case "thinking_delta":
                pending.append(.thinkingDelta(delta["thinking"] as? String ?? ""))
            default:
                break
            }
        case "content_block_stop":
            if blockKinds[event["index"] as? Int ?? -1] == "thinking" { pending.append(.thinkingEnd("")) }
        case "message_stop":
            pending.append(.assistantMessage(text: replyText, stopReason: "stop", error: nil))
        default:
            break
        }
    }
    private var replyStartedAfterResult = false

    /// The start-up answer: models, effort levels and commands.
    private func started(_ body: [String: Any]) {
        var seen = Set<String>()
        for entry in body["models"] as? [[String: Any]] ?? [] {
            guard let value = entry["value"] as? String, value != "default" else { continue }
            let resolved = entry["resolvedModel"] as? String ?? value
            guard seen.insert(resolved).inserted else { continue }
            effortLevels[resolved] = entry["supportedEffortLevels"] as? [String] ?? []
            let name = (entry["displayName"] as? String).map { $0.hasPrefix("claude-") ? Self.prettyName($0) : $0 } ?? resolved
            if let model = PiModel(["provider": "anthropic", "id": resolved, "name": name, "reasoning": true,
                                    "input": ["text", "image"]]) {
                models.append(model)
            }
        }
        commands = (body["commands"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let name = entry["name"] as? String else { return nil }
            var description = entry["description"] as? String ?? ""
            if let ending = entry["descriptionEnding"] as? String, description.hasSuffix(ending) {
                description = String(description.dropLast(ending.count))
            }
            return PiCommand(name: name, description: description, source: .skill)
        }
        if currentModel == nil, let defaultEntry = (body["models"] as? [[String: Any]])?.first(where: { $0["value"] as? String == "default" }),
           let resolved = defaultEntry["resolvedModel"] as? String {
            currentModel = model(resolved)
        }
        ready = true
        let held = waiting
        waiting = []
        held.forEach(answer)
    }

    // MARK: Helpers (called with the lock held)

    private func model(_ resolved: String) -> PiModel? {
        models.first { $0.modelID == resolved }
            ?? PiModel(["provider": "anthropic", "id": resolved, "name": Self.prettyName(resolved), "reasoning": true, "input": ["text", "image"]])
    }

    private func respond(_ command: String, success: Bool = true, error: String? = nil, payload: ResponsePayload = .none) {
        pending.append(.response(command: command, success: success, error: error, payload: payload))
    }

    private func control(_ subtype: String, _ fields: [String: Any], for command: String, value: String = "") {
        requestCount += 1
        let id = "r\(requestCount)"
        requests[id] = (command, value)
        var request = fields
        request["subtype"] = subtype
        write(["type": "control_request", "request_id": id, "request": request])
    }

    private func write(_ object: [String: Any]) {
        guard let json = try? JSONSerialization.data(withJSONObject: object) else { return }
        let line = json + [0x0A]
        let handle = stdin.fileHandleForWriting
        writeQueue.async { try? handle.write(contentsOf: line) }
    }

    /// Wakes the consumer if anything is waiting.
    private func flush() {
        lock.lock()
        let any = !pending.isEmpty
        lock.unlock()
        if any { continuation.yield() }
    }

    /// "anthropic/claude-opus-5-5" or "claude-opus-5-5" as Claude Code takes it.
    static func modelValue(_ id: String) -> String {
        id.hasPrefix("anthropic/") ? String(id.dropFirst("anthropic/".count)) : id
    }

    /// Reins shows skills as "/skill:name", the way Pi takes them; Claude
    /// Code takes "/name".
    static func claudeCommand(_ text: String) -> String {
        text.hasPrefix("/skill:") ? "/" + text.dropFirst(7) : text
    }

    /// "claude-opus-5-5" → "Opus 5.5".
    static func prettyName(_ id: String) -> String {
        var parts = id.replacingOccurrences(of: "claude-", with: "").split(separator: "-").map(String.init)
        if parts.last?.count == 8, Int(parts.last!) != nil { parts.removeLast() }
        guard let family = parts.first else { return id }
        let version = parts.dropFirst().joined(separator: ".")
        return family.prefix(1).uppercased() + family.dropFirst() + (version.isEmpty ? "" : " " + version)
    }

    /// Where Claude Code saved a session, found by its id.
    static func sessionFile(id: String) -> String? {
        let projects = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/projects")
        let folders = (try? FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)) ?? []
        return folders.lazy.map { $0.appending(path: "\(id).jsonl").path }.first(where: FileManager.default.fileExists(atPath:))
    }

    // MARK: Saved history

    /// A saved Claude Code session's messages, oldest first, in the shape
    /// Pi's history uses. Side conversations (subagents) and housekeeping
    /// entries are left out.
    public static func history(at path: String) -> [HistoryMessage] {
        guard let data = FileManager.default.contents(atPath: path) else { return [] }
        var result: [HistoryMessage] = []
        for line in data.split(separator: 0x0A) {
            guard let entry = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  let type = entry["type"] as? String, type == "user" || type == "assistant",
                  entry["isSidechain"] as? Bool != true, entry["isMeta"] as? Bool != true,
                  entry["isCompactSummary"] as? Bool != true,
                  let message = entry["message"] as? [String: Any]
            else { continue }
            if type == "assistant" {
                let blocks = (message["content"] as? [[String: Any]] ?? []).compactMap { block -> [String: Any]? in
                    switch block["type"] as? String {
                    case "text": return block
                    case "thinking": return block
                    case "tool_use": return ["type": "toolCall", "id": block["id"] ?? "", "name": block["name"] ?? "tool", "arguments": block["input"] ?? [:]]
                    default: return nil
                    }
                }
                if let item = HistoryMessage(["role": "assistant", "content": blocks]) { result.append(item) }
            } else if let text = message["content"] as? String {
                guard !text.hasPrefix("<"), let item = HistoryMessage(["role": "user", "content": text]) else { continue }
                result.append(item)
            } else {
                var userBlocks: [[String: Any]] = []
                for block in message["content"] as? [[String: Any]] ?? [] {
                    switch block["type"] as? String {
                    case "tool_result":
                        if let item = HistoryMessage(["role": "toolResult", "toolCallId": block["tool_use_id"] ?? "",
                                                      "isError": block["is_error"] ?? false, "content": block["content"] ?? ""]) {
                            result.append(item)
                        }
                    case "text":
                        if let text = block["text"] as? String, !text.hasPrefix("<") { userBlocks.append(block) }
                    case "image":
                        let source = block["source"] as? [String: Any] ?? [:]
                        userBlocks.append(["type": "image", "data": source["data"] ?? ""])
                    default:
                        break
                    }
                }
                if !userBlocks.isEmpty, let item = HistoryMessage(["role": "user", "content": userBlocks]) { result.append(item) }
            }
        }
        return result
    }
}
