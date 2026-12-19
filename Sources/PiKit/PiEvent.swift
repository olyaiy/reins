import Foundation
import Synchronization

/// The subset of Pi's RPC records the app acts on.
/// Wire format: docs/json.md and docs/rpc-commands.md in the Pi package.
public enum PiEvent: Sendable {
    case response(command: String, success: Bool, error: String?, payload: ResponsePayload)
    case agentStart
    case textDelta(String)
    case thinkingStart
    case thinkingDelta(String)
    /// The thinking block's authoritative text.
    case thinkingEnd(String)
    /// The model started writing a tool call; its arguments come at the end.
    case toolCallStart(id: String, name: String)
    case toolCallEnd(id: String, name: String, arguments: [String: String])
    case toolStart(id: String, name: String, arguments: [String: String])
    case toolUpdate(id: String, output: String)
    case toolEnd(id: String, output: String, isError: Bool, duration: TimeInterval?)
    /// The authoritative final assistant message; replaces whatever was streamed.
    case assistantMessage(text: String, stopReason: String, error: String?)
    /// Pi has no automatic work left for this run.
    case agentSettled(aborted: Bool)
    case thinkingLevelChanged(String)
    /// A user message entered the conversation: the first prompt, or a
    /// queued or steering message Pi has just taken.
    case userMessage(text: String)
    /// The Pi process went away.
    case exited(code: Int32)
}

public enum ResponsePayload: Sendable {
    case none
    case state(SessionState)
    case models([PiModel])
    case model(PiModel)
    case thinkingLevels([String])
    case history([HistoryMessage])
    case commands([PiCommand])
    /// Entry ids of the user messages a chat can be forked from, in order.
    case forkPoints([String])
    case forked(cancelled: Bool)
}

/// Something a prompt can start with "/name" to run: a skill, a prompt
/// template, or an extension's command.
public struct PiCommand: Identifiable, Sendable, Hashable, Codable {
    public enum Source: String, Sendable, Codable { case skill, prompt, `extension` }
    /// What follows the slash, such as "skill:aside-browser".
    public var name: String
    public var description: String
    public var source: Source
    public var path: String?
    public var id: String { name }

    /// `<skill name="x" …>…</skill>` at the start of a saved message, as
    /// Pi expands "/skill:x", becomes "/skill:x" again.
    public static func collapsingSkill(_ text: String) -> String {
        guard text.hasPrefix("<skill name=\""),
              let nameEnd = text.dropFirst(13).firstIndex(of: "\""),
              let close = text.range(of: "</skill>")
        else { return text }
        let name = String(text[text.index(text.startIndex, offsetBy: 13)..<nameEnd])
        let rest = text[close.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        return "/skill:\(name)" + (rest.isEmpty ? "" : " " + rest)
    }

    /// A message's leading "/command", split from what follows it.
    public static func leading(_ text: String) -> (command: String, rest: String)? {
        guard text.hasPrefix("/"), let first = text.split(separator: " ", maxSplits: 1).first,
              first.count > 1, !first.dropFirst().contains("/")
        else { return nil }
        let rest = text.dropFirst(first.count).trimmingCharacters(in: .whitespacesAndNewlines)
        return (String(first.dropFirst()), rest)
    }

    /// The name people know it by: "aside-browser", not "skill:aside-browser".
    public var title: String {
        name.hasPrefix("skill:") ? String(name.dropFirst(6)) : name
    }

    public init(name: String, description: String, source: Source, path: String? = nil) {
        self.name = name
        self.description = description
        self.source = source
        self.path = path
    }

    init?(_ object: [String: Any]) {
        guard let name = object["name"] as? String, !name.isEmpty else { return nil }
        self.name = name
        self.description = object["description"] as? String ?? ""
        self.source = Source(rawValue: object["source"] as? String ?? "") ?? .`extension`
        self.path = (object["sourceInfo"] as? [String: Any])?["path"] as? String
    }
}

/// A message from a saved conversation, as `get_messages` returns it.
public struct HistoryMessage: Sendable {
    public enum Role: Sendable { case user, assistant, toolResult }
    /// The pieces of an assistant message, in the order they were written.
    public enum Part: Sendable {
        case text(String)
        case thinking(String)
        case toolCall(id: String, name: String, arguments: [String: String])
    }
    public var role: Role
    public var text: String
    public var images: [Data]
    public var parts: [Part] = []
    /// For tool results: which call, what it returned, and whether it failed.
    public var toolCallID: String?
    public var isError = false
    /// For a reply that failed: the provider's error, and the model that failed.
    public var failure: String?
    public var failedModel: PiModel?

    init?(_ object: [String: Any]) {
        switch object["role"] as? String {
        case "user": role = .user
        case "assistant": role = .assistant
        case "toolResult": role = .toolResult
        default: return nil
        }
        var text = ""
        var images: [Data] = []
        if let string = object["content"] as? String {
            text = string
            parts = [.text(string)]
        } else if let blocks = object["content"] as? [[String: Any]] {
            for block in blocks {
                switch block["type"] as? String {
                case "text":
                    let piece = block["text"] as? String ?? ""
                    text += piece
                    if case .text(let earlier) = parts.last { parts[parts.count - 1] = .text(earlier + piece) } else { parts.append(.text(piece)) }
                case "thinking":
                    if let thinking = block["thinking"] as? String, !thinking.isEmpty { parts.append(.thinking(thinking)) }
                case "toolCall":
                    parts.append(.toolCall(id: block["id"] as? String ?? UUID().uuidString, name: block["name"] as? String ?? "tool",
                                           arguments: WorkStep.arguments(block["arguments"])))
                case "image":
                    if let base64 = block["data"] as? String, let data = Data(base64Encoded: base64) { images.append(data) }
                default: break
                }
            }
        }
        // Pi saves a /skill message with the skill's whole file in front;
        // show it as the command that was typed.
        if role == .user {
            text = PiCommand.collapsingSkill(text)
            parts = parts.map { if case .text(let t) = $0 { return .text(PiCommand.collapsingSkill(t)) } else { return $0 } }
        }
        if role == .toolResult {
            toolCallID = object["toolCallId"] as? String
            isError = object["isError"] as? Bool ?? false
            self.text = WorkStep.output(object)
            self.images = []
            return
        }
        if role == .assistant, object["stopReason"] as? String == "error" {
            failure = object["errorMessage"] as? String ?? "The reply failed."
            if let provider = object["provider"] as? String, let id = object["model"] as? String {
                failedModel = PiModel(["provider": provider, "id": id])
            }
        }
        guard !text.isEmpty || !images.isEmpty || !parts.isEmpty || failure != nil else { return nil }
        self.text = text
        self.images = images
    }
}

public struct PiModel: Hashable, Identifiable, Sendable, Codable {
    public var provider: String
    public var modelID: String
    public var name: String
    public var reasoning: Bool
    public var contextWindow: Int?
    /// Input kinds the model accepts, such as "text" and "image".
    public var input: [String]
    /// US dollars per million tokens, as Pi's catalog lists them.
    public var costInput: Double?
    public var costOutput: Double?

    /// The "provider/id" form the command line accepts.
    public var id: String { "\(provider)/\(modelID)" }

    init(provider: String, modelID: String, name: String, reasoning: Bool, contextWindow: Int?,
         input: [String], costInput: Double?, costOutput: Double?) {
        self.provider = provider
        self.modelID = modelID
        self.name = name
        self.reasoning = reasoning
        self.contextWindow = contextWindow
        self.input = input
        self.costInput = costInput
        self.costOutput = costOutput
    }

    init?(_ object: [String: Any]?) {
        guard let object, let provider = object["provider"] as? String, let id = object["id"] as? String
        else { return nil }
        self.provider = provider
        self.modelID = id
        self.name = object["name"] as? String ?? id
        self.reasoning = object["reasoning"] as? Bool ?? false
        self.contextWindow = object["contextWindow"] as? Int
        self.input = object["input"] as? [String] ?? ["text"]
        let cost = object["cost"] as? [String: Any]
        self.costInput = (cost?["input"] as? NSNumber)?.doubleValue
        self.costOutput = (cost?["output"] as? NSNumber)?.doubleValue
    }
}

/// Fields of `get_state` the UI shows.
public struct SessionState: Sendable {
    public var model: PiModel?
    public var thinkingLevel: String?
    public var sessionFile: String?
    public var sessionName: String?
    public var autoCompaction: Bool?
}

/// The model list, Pi's largest record by far: over half a megabyte for a
/// thousand models, most of it settings Reins never reads. It's asked for
/// whenever Pi's catalog may have changed, which usually it hasn't, so an
/// answer byte for byte the same as the last one isn't parsed again.
enum ModelListRecord {
    private static let marker = Data(#""command":"get_available_models""#.utf8)
    /// The last answer and what it parsed to. Every Pi process answers
    /// with the same bytes, so one copy serves them all.
    private static let last = Mutex<(bytes: Data, models: [PiModel])?>(nil)

    /// The event for a model-list record, or nil for any other record.
    static func event(_ line: Data) -> PiEvent? {
        // Nothing else is this long and names the command near its start.
        guard line.count > 4096, line.prefix(160).range(of: marker) != nil else { return nil }
        let models: [PiModel]
        if let cached = last.withLock({ $0.flatMap { $0.bytes == line ? $0.models : nil } }) {
            models = cached
        } else {
            guard let decoded = try? JSONDecoder().decode(Response.self, from: line), decoded.success else { return nil }
            models = decoded.data.models.map(PiModel.init)
            last.withLock { $0 = (Data(line), models) }
        }
        return .response(command: "get_available_models", success: true, error: nil, payload: .models(models))
    }

    /// Only the fields Reins shows; the decoder skips the rest unread.
    private struct Response: Decodable {
        struct Body: Decodable { let models: [Entry] }
        let success: Bool
        let data: Body
    }

    fileprivate struct Entry: Decodable {
        struct Cost: Decodable { let input: Double?; let output: Double? }
        let id: String
        let provider: String
        let name: String?
        let reasoning: Bool?
        let contextWindow: Int?
        let input: [String]?
        let cost: Cost?
    }
}

extension PiModel {
    fileprivate init(_ entry: ModelListRecord.Entry) {
        self.init(
            provider: entry.provider, modelID: entry.id, name: entry.name ?? entry.id,
            reasoning: entry.reasoning ?? false, contextWindow: entry.contextWindow,
            input: entry.input ?? ["text"], costInput: entry.cost?.input, costOutput: entry.cost?.output
        )
    }
}

extension PiEvent {
    /// Parses one JSONL record. Returns nil for records the app ignores.
    static func parse(line: Data) -> PiEvent? {
        if let models = ModelListRecord.event(line) { return models }
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let type = object["type"] as? String
        else { return nil }

        switch type {
        case "message_update":
            guard let update = object["assistantMessageEvent"] as? [String: Any],
                  let kind = update["type"] as? String
            else { return nil }
            switch kind {
            case "text_delta": return .textDelta(update["delta"] as? String ?? "")
            case "thinking_start": return .thinkingStart
            case "thinking_delta": return .thinkingDelta(update["delta"] as? String ?? "")
            case "thinking_end": return .thinkingEnd(update["content"] as? String ?? "")
            case "toolcall_start":
                return .toolCallStart(id: update["id"] as? String ?? "", name: update["toolName"] as? String ?? "tool")
            case "toolcall_end":
                let call = update["toolCall"] as? [String: Any] ?? [:]
                return .toolCallEnd(id: call["id"] as? String ?? "", name: call["name"] as? String ?? "tool",
                                    arguments: WorkStep.arguments(call["arguments"]))
            default: return nil
            }

        case "message_end":
            guard let message = object["message"] as? [String: Any],
                  message["role"] as? String == "assistant"
            else { return nil }
            let blocks = message["content"] as? [[String: Any]] ?? []
            let text = blocks
                .filter { $0["type"] as? String == "text" }
                .compactMap { $0["text"] as? String }
                .joined()
            return .assistantMessage(
                text: text,
                stopReason: message["stopReason"] as? String ?? "stop",
                error: message["errorMessage"] as? String
            )

        case "message_start":
            guard let message = object["message"] as? [String: Any], message["role"] as? String == "user" else { return nil }
            if let text = message["content"] as? String { return .userMessage(text: text) }
            let blocks = message["content"] as? [[String: Any]] ?? []
            return .userMessage(text: blocks.compactMap { $0["text"] as? String }.joined())

        case "agent_start":
            return .agentStart

        case "tool_execution_start":
            return .toolStart(id: object["toolCallId"] as? String ?? "", name: object["toolName"] as? String ?? "tool",
                              arguments: WorkStep.arguments(object["args"]))
        case "tool_execution_update":
            return .toolUpdate(id: object["toolCallId"] as? String ?? "", output: WorkStep.output(object["partialResult"]))
        case "tool_execution_end":
            return .toolEnd(id: object["toolCallId"] as? String ?? "", output: WorkStep.output(object["result"]),
                            isError: object["isError"] as? Bool ?? false,
                            duration: (object["durationMs"] as? NSNumber).map { $0.doubleValue / 1000 })

        case "agent_settled":
            return .agentSettled(aborted: object["aborted"] as? Bool ?? false)

        case "thinking_level_changed":
            return (object["level"] as? String).map(PiEvent.thinkingLevelChanged)

        case "response":
            let command = object["command"] as? String ?? ""
            let data = object["data"] as? [String: Any]
            var payload = ResponsePayload.none
            switch command {
            case "get_state":
                if let data {
                    payload = .state(SessionState(
                        model: PiModel(data["model"] as? [String: Any]),
                        thinkingLevel: data["thinkingLevel"] as? String,
                        sessionFile: data["sessionFile"] as? String,
                        sessionName: data["sessionName"] as? String,
                        autoCompaction: data["autoCompactionEnabled"] as? Bool
                    ))
                }
            case "get_available_models":
                let models = data?["models"] as? [[String: Any]] ?? []
                payload = .models(models.compactMap(PiModel.init))
            case "set_model":
                if let model = PiModel(data) { payload = .model(model) }
            case "get_available_thinking_levels":
                payload = .thinkingLevels(data?["levels"] as? [String] ?? [])
            case "get_messages":
                let messages = data?["messages"] as? [[String: Any]] ?? []
                payload = .history(messages.compactMap(HistoryMessage.init))
            case "get_fork_messages":
                let points = data?["messages"] as? [[String: Any]] ?? []
                payload = .forkPoints(points.compactMap { $0["entryId"] as? String })
            case "fork":
                if object["success"] as? Bool == true { payload = .forked(cancelled: data?["cancelled"] as? Bool ?? false) }
            case "get_commands":
                let commands = data?["commands"] as? [[String: Any]] ?? []
                payload = .commands(commands.compactMap(PiCommand.init))
            default:
                break
            }
            return .response(
                command: command,
                success: object["success"] as? Bool ?? false,
                error: object["error"] as? String,
                payload: payload
            )

        default:
            return nil
        }
    }
}

/// One thing the agent did while working on a reply: a stretch of thinking,
/// or one tool call and what came back.
public struct WorkStep: Identifiable, Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case thinking
        case tool(name: String)
    }
    public enum Status: Sendable, Equatable { case running, done, failed }

    public let id: String
    public var kind: Kind
    public var status: Status = .running
    /// Thinking text, or what the tool returned.
    public var text = ""
    /// The tool's arguments, each as text.
    public var arguments: [String: String] = [:]
    public var startedAt: Date?
    public var duration: TimeInterval?

    public init(id: String, kind: Kind, status: Status = .running) {
        self.id = id
        self.kind = kind
        self.status = status
        self.startedAt = status == .running ? .now : nil
    }

    /// Tool output past this is cut; the chat only previews it.
    static let outputLimit = 6000

    static func arguments(_ value: Any?) -> [String: String] {
        guard let object = value as? [String: Any] else { return [:] }
        return object.mapValues { value in
            if let string = value as? String { return string }
            if let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys]) {
                return String(decoding: data, as: UTF8.self)
            }
            return "\(value)"
        }
    }

    /// The text of a tool result: `{content: [{type: "text", text}]}`.
    static func output(_ value: Any?) -> String {
        guard let object = value as? [String: Any] else { return (value as? String) ?? "" }
        let text: String
        if let string = object["content"] as? String {
            text = string
        } else {
            let blocks = object["content"] as? [[String: Any]] ?? []
            text = blocks.compactMap { $0["text"] as? String }.joined(separator: "\n")
        }
        return text.count > outputLimit ? String(text.prefix(outputLimit)) + "\n…" : text
    }
}
