import Foundation
import Observation

public struct ChatMessage: Identifiable, Sendable {
    public enum Role: Sendable { case user, assistant, error }

    public let id = UUID()
    public var role: Role
    public var text: String
    public var isStreaming = false
    /// Images attached to a user message, as encoded file data.
    public var images: [Data] = []
    /// Parsed once when the message is final; empty while streaming.
    public var blocks: [MessageBlock] = []
}

/// A message sent mid-reply that Pi hasn't taken yet.
public struct QueuedMessage: Identifiable, Sendable {
    public let id = UUID()
    public var text: String
    public var images: [Data]
    public var mode: ChatSession.SendMode
}

/// An image to send with a prompt.
public struct ImageAttachment: Identifiable, Sendable {
    public let id = UUID()
    public var data: Data
    public var mimeType: String
    public init(data: Data, mimeType: String) {
        self.data = data
        self.mimeType = mimeType
    }
}

/// A final message split into prose and fenced code.
public enum MessageBlock: Sendable {
    case text(AttributedString)
    case code(language: String, code: String)

    /// Splits on ``` fences; prose gets inline markdown (bold, italics, links, `code`).
    static func parse(_ source: String) -> [MessageBlock] {
        var blocks: [MessageBlock] = []
        var prose: [Substring] = []
        var code: [Substring] = []
        var language: String?

        func flushProse() {
            let text = prose.joined(separator: "\n").trimmingCharacters(in: .newlines)
            prose.removeAll()
            guard !text.isEmpty else { return }
            let attributed = (try? AttributedString(
                markdown: text,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )) ?? AttributedString(text)
            blocks.append(.text(attributed))
        }

        for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if let lang = language {
                    blocks.append(.code(language: lang, code: code.joined(separator: "\n")))
                    code.removeAll()
                    language = nil
                } else {
                    flushProse()
                    language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                }
            } else if language != nil {
                code.append(line)
            } else {
                prose.append(line)
            }
        }
        // An unclosed fence still shows as code.
        if let lang = language { blocks.append(.code(language: lang, code: code.joined(separator: "\n"))) }
        flushProse()
        return blocks
    }
}

/// One chat: owns a Pi process and the transcript the UI shows.
@MainActor
@Observable
public final class ChatSession: Identifiable {
    public enum Status: Equatable, Sendable { case ready, failed(String) }

    public nonisolated let id = UUID()
    /// The configuration this chat was started with; it does not change afterwards.
    public let agent: AgentConfig

    public private(set) var messages: [ChatMessage] = []
    public private(set) var title = "New chat"
    /// When this chat last had a message; the sidebar sorts by it.
    public private(set) var lastActivity: Date
    public private(set) var isRunning = false
    public private(set) var status: Status = .ready
    public private(set) var model: PiModel?
    public private(set) var availableModels: [PiModel] = []
    public private(set) var thinkingLevel = ""
    public private(set) var thinkingLevels: [String] = []
    /// The session file Pi writes to. Known straight away for a resumed
    /// chat; for a new one, once Pi reports it after the first request.
    public private(set) var sessionFile: String?
    /// Opened from a saved chat (resumed or duplicated) rather than started fresh.
    public let isResumed: Bool
    /// A fresh chat nobody has written in yet. The app keeps one ready, out
    /// of sight, so a new chat starts instantly.
    public var isUntouched: Bool { !isResumed && messages.isEmpty }
    /// Pi summarises older messages when the context window is nearly full.
    public private(set) var autoCompaction = true
    /// Pi retries on overload, rate limits and server errors.
    public private(set) var autoRetry = true
    /// What a message sent while the agent is working does: redirect the
    /// current run, or wait and go after it.
    /// Messages sent while a reply was running, waiting for Pi to take them.
    public private(set) var queued: [QueuedMessage] = []
    /// Time from pressing send to the first visible token of the last reply.
    public private(set) var timeToFirstToken: Duration?

    @ObservationIgnored private var pi: PiProcess?
    @ObservationIgnored private var sentAt: ContinuousClock.Instant?
    @ObservationIgnored private var hasCustomTitle = false
    @ObservationIgnored private var appliedDefaultThinking = false
    /// Called when a run settles, so the app can refresh its list of saved chats.
    @ObservationIgnored public var onSettled: (() -> Void)?

    /// Spawns Pi immediately, so startup is paid before the first prompt.
    public init(options: PiProcess.Options = PiProcess.Options(), title: String? = nil, lastActivity: Date = .now) {
        agent = options.agent
        self.lastActivity = lastActivity
        sessionFile = options.sessionFile
        isResumed = options.sessionFile != nil || options.forkFile != nil
        if let title {
            self.title = title
            hasCustomTitle = true
        }
        do {
            let pi = try PiProcess(options: options)
            self.pi = pi
            pi.send(["type": "get_state"])
            pi.send(["type": "get_available_models"])
            pi.send(["type": "get_available_thinking_levels"])
            if isResumed { pi.send(["type": "get_messages"]) }
            Task { [weak self] in
                for await batch in pi.events {
                    guard let self else { break }
                    self.handle(batch)
                }
            }
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// While a reply runs, a message either waits for it to finish (queue)
    /// or is slipped in at the next step to redirect it (steer).
    public enum SendMode: Sendable { case queue, steer }

    public func send(_ text: String, images: [ImageAttachment] = [], mode: SendMode = .queue) {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty || !images.isEmpty, let pi else { return }

        if messages.isEmpty, !hasCustomTitle { title = prompt.isEmpty ? "Image" : String(prompt.prefix(48)) }
        lastActivity = .now
        // Mid-run messages wait above the composer until Pi takes them, so
        // they land in the transcript where they really happened.
        if isRunning {
            queued.append(QueuedMessage(text: prompt, images: images.map(\.data), mode: mode))
        } else {
            messages.append(ChatMessage(role: .user, text: prompt, images: images.map(\.data)))
        }

        var command: [String: Any] = ["type": "prompt", "message": prompt]
        if !images.isEmpty {
            command["images"] = images.map {
                ["type": "image", "data": $0.data.base64EncodedString(), "mimeType": $0.mimeType]
            }
        }
        if isRunning {
            command["streamingBehavior"] = mode == .steer ? "steer" : "followUp"
        } else {
            isRunning = true
            sentAt = .now
            timeToFirstToken = nil
            messages.append(ChatMessage(role: .assistant, text: "", isStreaming: true))
        }
        pi.send(command)
    }

    public func stop() {
        pi?.send(["type": "abort"])
    }

    public func setModel(_ model: PiModel) {
        pi?.send(["type": "set_model", "provider": model.provider, "modelId": model.modelID])
    }

    public func setThinkingLevel(_ level: String) {
        thinkingLevel = level
        pi?.send(["type": "set_thinking_level", "level": level])
    }

    public func setAutoCompaction(_ enabled: Bool) {
        autoCompaction = enabled
        pi?.send(["type": "set_auto_compaction", "enabled": enabled])
    }

    public func setAutoRetry(_ enabled: Bool) {
        autoRetry = enabled
        pi?.send(["type": "set_auto_retry", "enabled": enabled])
    }

    public func rename(_ name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        title = name
        hasCustomTitle = true
        pi?.send(["type": "set_session_name", "name": name])
    }

    public func close() {
        pi?.shutdown()
        pi = nil
    }

    private func handle(_ batch: [PiEvent]) {
        // Fold every text delta in the batch into one transcript mutation.
        var pendingText = ""

        func flush() {
            guard !pendingText.isEmpty else { return }
            if let sentAt, timeToFirstToken == nil { timeToFirstToken = .now - sentAt }
            if let last = messages.indices.last, messages[last].isStreaming {
                messages[last].text += pendingText
            } else {
                messages.append(ChatMessage(role: .assistant, text: pendingText, isStreaming: true))
            }
            pendingText = ""
        }

        for event in batch {
            switch event {
            case .textDelta(let delta):
                pendingText += delta

            case .assistantMessage(let text, _, let error):
                flush()
                if let last = messages.indices.last, messages[last].isStreaming {
                    if text.isEmpty {
                        messages.remove(at: last)
                    } else {
                        messages[last].text = text
                        messages[last].isStreaming = false
                        messages[last].blocks = MessageBlock.parse(text)
                    }
                } else if !text.isEmpty {
                    messages.append(ChatMessage(role: .assistant, text: text, blocks: MessageBlock.parse(text)))
                }
                if let error { messages.append(ChatMessage(role: .error, text: error)) }

            case .userMessage(let text):
                // Pi took a queued or steering message: close the reply so far,
                // then show the message and start a new reply under it.
                guard !queued.isEmpty else { break }
                flush()
                let index = queued.firstIndex { $0.text == text } ?? 0
                let next = queued.remove(at: index)
                finishStreamingMessage()
                messages.append(ChatMessage(role: .user, text: next.text, images: next.images))
                messages.append(ChatMessage(role: .assistant, text: "", isStreaming: true))
                isRunning = true

            case .agentSettled:
                flush()
                finishRun()
                // Anything still waiting was dropped, for example by Stop.
                queued.removeAll()
                onSettled?()
                // The session file exists once the first request has been made.
                if sessionFile == nil { pi?.send(["type": "get_state"]) }

            case .response(let command, let success, let error, let payload):
                switch payload {
                case .state(let state):
                    model = state.model ?? model
                    thinkingLevel = state.thinkingLevel ?? thinkingLevel
                    sessionFile = state.sessionFile ?? sessionFile
                    autoCompaction = state.autoCompaction ?? autoCompaction
                case .models(let models):
                    availableModels = models
                case .model(let newModel):
                    model = newModel
                    // Each model supports its own set of thinking levels.
                    pi?.send(["type": "get_available_thinking_levels"])
                    pi?.send(["type": "get_state"])
                case .history(let history):
                    // Only fill an untouched transcript; a live chat already has its messages.
                    if messages.isEmpty {
                        messages = history.map { item in
                            switch item.role {
                            case .user:
                                ChatMessage(role: .user, text: item.text, images: item.images)
                            case .assistant:
                                ChatMessage(role: .assistant, text: item.text, blocks: MessageBlock.parse(item.text))
                            }
                        }
                    }
                case .thinkingLevels(let levels):
                    thinkingLevels = levels
                    // Start on the default thinking level once, if this model offers it.
                    if !appliedDefaultThinking, !agent.thinking.isEmpty {
                        appliedDefaultThinking = true
                        if levels.contains(agent.thinking), agent.thinking != thinkingLevel {
                            setThinkingLevel(agent.thinking)
                        }
                    }
                case .none:
                    if !success {
                        flush()
                        messages.append(ChatMessage(role: .error, text: error ?? "\(command) failed"))
                        if command == "prompt" { finishRun() }
                    }
                }

            case .thinkingLevelChanged(let level):
                thinkingLevel = level

            case .exited(let code):
                flush()
                finishRun()
                if pi != nil { status = .failed("The agent process exited (code \(code)).") }
                pi = nil

            case .agentStart, .thinkingDelta, .toolCall:
                break
            }
        }
        flush()
    }

    private func finishRun() {
        isRunning = false
        sentAt = nil
        finishStreamingMessage()
    }

    private func finishStreamingMessage() {
        if let last = messages.indices.last, messages[last].isStreaming {
            if messages[last].text.isEmpty {
                messages.remove(at: last)
            } else {
                messages[last].isStreaming = false
                messages[last].blocks = MessageBlock.parse(messages[last].text)
            }
        }
    }

}
