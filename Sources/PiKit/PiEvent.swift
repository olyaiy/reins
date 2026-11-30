import Foundation

/// The subset of Pi's RPC records the app acts on.
/// Wire format: docs/json.md and docs/rpc-commands.md in the Pi package.
public enum PiEvent: Sendable {
    case response(command: String, success: Bool, error: String?, payload: ResponsePayload)
    case agentStart
    case textDelta(String)
    case thinkingDelta
    case toolCall(name: String)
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
}

/// A message from a saved conversation, as `get_messages` returns it.
public struct HistoryMessage: Sendable {
    public enum Role: Sendable { case user, assistant }
    public var role: Role
    public var text: String
    public var images: [Data]

    init?(_ object: [String: Any]) {
        switch object["role"] as? String {
        case "user": role = .user
        case "assistant": role = .assistant
        default: return nil
        }
        var text = ""
        var images: [Data] = []
        if let string = object["content"] as? String {
            text = string
        } else if let blocks = object["content"] as? [[String: Any]] {
            for block in blocks {
                switch block["type"] as? String {
                case "text": text += block["text"] as? String ?? ""
                case "image":
                    if let base64 = block["data"] as? String, let data = Data(base64Encoded: base64) { images.append(data) }
                default: break
                }
            }
        }
        guard !text.isEmpty || !images.isEmpty else { return nil }
        self.text = text
        self.images = images
    }
}

public struct PiModel: Hashable, Identifiable, Sendable {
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

extension PiEvent {
    /// Parses one JSONL record. Returns nil for records the app ignores.
    static func parse(line: Data) -> PiEvent? {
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
            case "thinking_delta": return .thinkingDelta
            case "toolcall_start": return .toolCall(name: update["toolName"] as? String ?? "tool")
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
