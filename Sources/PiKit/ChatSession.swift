import Foundation
import Observation

public struct ChatMessage: Identifiable, Sendable {
    /// `work` holds a run of steps (thinking, tool calls) between pieces of text.
    public enum Role: Sendable { case user, assistant, error, work }

    public let id = UUID()
    public var role: Role
    public var text: String
    public var isStreaming = false
    /// Images attached to a user message, as encoded file data.
    public var images: [Data] = []
    /// For `error` messages: the model that couldn't answer.
    public var failedModel: PiModel?
    /// The reply as markdown blocks, built up as it streams.
    public var markdown = StreamingMarkdown()
    /// For `work` messages: the steps, in order.
    public var steps: [WorkStep] = [] { didSet { revision += 1 } }
    /// Changes whenever the steps do, so views can tell cheaply.
    public private(set) var revision = 0

    public init(role: Role, text: String, isStreaming: Bool = false, images: [Data] = []) {
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.images = images
        if role == .assistant {
            if isStreaming { markdown.append(text) } else { markdown = StreamingMarkdown(finished: text) }
        }
    }
}

/// A message sent mid-reply that Pi hasn't taken yet.
public struct QueuedMessage: Identifiable, Sendable {
    public let id = UUID()
    public var text: String
    /// Kept whole, so the message can be put back in Pi's queue as it was.
    public var attachments: [ImageAttachment]
    public var mode: ChatSession.SendMode
    public var images: [Data] { attachments.map(\.data) }
}

/// An image to send with a prompt.
public struct ImageAttachment: Identifiable, Sendable, Codable {
    public var id = UUID()
    public var data: Data
    public var mimeType: String
    public init(data: Data, mimeType: String) {
        self.data = data
        self.mimeType = mimeType
    }
}

/// A place in a transcript: the message at the top of the view, by its
/// position in the chat, and how far into it the view starts. Messages
/// come from the chat's file in the same order every time, so it holds
/// across launches.
public struct ReadingPosition: Codable, Equatable, Sendable {
    public var message: Int
    public var offset: Double
    public init(message: Int, offset: Double) {
        self.message = message
        self.offset = offset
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
    public private(set) var isRunning = false {
        didSet { if oldValue != isRunning { onRunChange?(self) } }
    }
    public private(set) var status: Status = .ready
    public private(set) var model: PiModel?
    /// Every model this chat's harness can run, shared with its other chats.
    public var availableModels: [PiModel] { catalog.models }
    /// One of them by its "provider/id", without a search.
    public func availableModel(id: String) -> PiModel? { catalog.model(id: id) }
    public private(set) var thinkingLevel = ""
    public private(set) var thinkingLevels: [String] = []
    /// The session file Pi writes to. Known straight away for a resumed
    /// chat; for a new one, once Pi reports it after the first request.
    public private(set) var sessionFile: String? {
        didSet { if oldValue != sessionFile { onRunChange?(self) } }
    }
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
    /// What's in the message box and not sent yet. It lives on the chat, so
    /// leaving the chat and coming back finds it as it was.
    public var draft = ""
    public var draftImages: [ImageAttachment] = []
    /// Where you were reading, when it wasn't the latest message; nil
    /// means at the bottom. Kept so coming back, in this launch or the
    /// next, opens the chat at the same place.
    public var readingPosition: ReadingPosition?
    /// Skills and commands picked from the slash menu for the next message.
    public var draftCommands: [PiCommand] = []
    /// What this chat's Pi can run with a slash: skills, prompt templates,
    /// extension commands.
    public private(set) var commands: [PiCommand] = []
    /// Time from pressing send to the first visible token of the last reply.
    public private(set) var timeToFirstToken: Duration?

    @ObservationIgnored private var pi: AgentProcess?
    /// How this chat's process is started, kept so it can be started again
    /// after sleeping.
    @ObservationIgnored private var launchOptions: PiProcess.Options
    /// The agent program this chat runs on.
    public let harness: Harness
    @ObservationIgnored private var catalog: HarnessCatalog { harness.catalog }
    /// Bumped whenever the process is replaced, so records from one that
    /// was put to sleep are never mistaken for the new one's.
    @ObservationIgnored private var generation = 0
    /// The process was shut down to save memory while the chat sat unused.
    /// Its transcript and settings stay; the next action starts it again.
    public private(set) var isAsleep = false
    @ObservationIgnored private var sentAt: ContinuousClock.Instant?
    @ObservationIgnored private var hasCustomTitle = false
    @ObservationIgnored private var appliedDefaultThinking = false
    /// Called when a run settles, so the app can refresh its list of saved chats.
    @ObservationIgnored public var onSettled: (() -> Void)?
    /// Called when a run starts or stops, or the session file becomes known,
    /// so the app can keep a record of work under way.
    @ObservationIgnored public var onRunChange: ((ChatSession) -> Void)?
    /// When this chat's run was cut off by Reins quitting, if it was and
    /// hasn't been continued.
    public var interruptedAt: Date?

    /// Picks the work back up after Reins quit in the middle of it.
    public func continueAfterInterruption() {
        interruptedAt = nil
        send("Continue where you left off. (Reins was closed while you were working; the last step may not have finished.)")
    }

    /// Spawns Pi immediately, so startup is paid before the first prompt.
    public init(options: PiProcess.Options = PiProcess.Options(), title: String? = nil, lastActivity: Date = .now) {
        agent = options.agent
        harness = options.harness
        launchOptions = options
        self.lastActivity = lastActivity
        sessionFile = options.sessionFile
        isResumed = options.sessionFile != nil || options.forkFile != nil
        if let title {
            self.title = title
            hasCustomTitle = true
        }
        start(loadingHistory: options.sessionFile ?? options.forkFile)
    }

    /// Starts the process and asks it for what the chat shows. With a file,
    /// the transcript is read straight from it, in milliseconds rather than
    /// after Pi's startup; Pi is asked only if the file can't be read.
    private func start(loadingHistory file: String?) {
        generation += 1
        let current = generation
        do {
            let pi = try harness.launch(launchOptions)
            self.pi = pi
            status = .ready
            pi.send(["type": "get_state"])
            if catalog.claimRefresh() { pi.send(["type": "get_available_models"]) }
            // Asked again when the harness's catalog changes while it runs.
            catalog.register(self) { [weak pi] in pi?.send(["type": "get_available_models"]) }
            pi.send(["type": "get_commands"])
            pi.send(["type": "get_available_thinking_levels"])
            if let file {
                let harness = harness
                Task.detached(priority: .userInitiated) { [weak self] in
                    let history = harness.history(at: file)
                    let messages = ChatSession.transcript(from: history)
                    await MainActor.run {
                        guard let self else { return }
                        if messages.isEmpty {
                            self.pi?.send(["type": "get_messages"])
                        } else {
                            // Anything sent before it loaded (a resumed run's
                            // "continue") goes after the history.
                            self.messages = messages + self.messages
                        }
                    }
                }
            }
            // One wake-up takes everything that arrived meanwhile.
            Task { [weak self] in
                for await _ in pi.signals {
                    guard let self, self.generation == current else { break }
                    let batch = pi.drain()
                    if !batch.isEmpty { self.handle(batch) }
                }
            }
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// Whether the process can be shut down without losing anything: the
    /// chat is saved, idle and has nothing waiting.
    public var canSleep: Bool {
        pi != nil && !isRunning && queued.isEmpty && pendingEdit == nil && sessionFile != nil && status == .ready
    }

    /// Shuts the process down. The transcript, model and settings stay on
    /// screen; `wake()` or any action that needs Pi starts it again.
    public func sleep() {
        guard canSleep, let pi else { return }
        generation += 1
        self.pi = nil
        isAsleep = true
        catalog.unregister(self)
        pi.shutdown()
    }

    /// Starts a sleeping chat's process again, resuming its session file,
    /// and puts back the settings it had.
    public func wake() {
        guard isAsleep, let file = sessionFile else { return }
        isAsleep = false
        launchOptions.sessionFile = file
        launchOptions.forkFile = nil
        // The session file remembers its model; don't override it.
        launchOptions.agent.defaultModel = ""
        appliedDefaultThinking = true
        start(loadingHistory: nil)
        guard let pi else { return }
        if let model { pi.send(["type": "set_model", "provider": model.provider, "modelId": model.modelID]) }
        if !thinkingLevel.isEmpty { pi.send(["type": "set_thinking_level", "level": thinkingLevel]) }
        if !autoCompaction { pi.send(["type": "set_auto_compaction", "enabled": false]) }
        if !autoRetry { pi.send(["type": "set_auto_retry", "enabled": false]) }
    }

    /// The process, started again first if the chat was asleep.
    private var awakePi: AgentProcess? {
        if isAsleep { wake() }
        return pi
    }

    /// While a reply runs, a message either waits for it to finish (queue)
    /// or is slipped in at the next step to redirect it (steer).
    public enum SendMode: Sendable { case queue, steer }

    public func send(_ text: String, images: [ImageAttachment] = [], mode: SendMode = .queue) {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty || !images.isEmpty, let pi = awakePi else { return }

        if messages.isEmpty, !hasCustomTitle {
            // A leading /command isn't what the chat is about; the words are.
            let words = PiCommand.leading(prompt).map { $0.rest.isEmpty ? $0.command.replacingOccurrences(of: "skill:", with: "") : $0.rest } ?? prompt
            title = words.isEmpty ? "Image" : String(words.prefix(48))
        }
        lastActivity = .now
        // Mid-run messages wait above the composer until Pi takes them, so
        // they land in the transcript where they really happened.
        if isRunning {
            queued.append(QueuedMessage(text: prompt, attachments: images, mode: mode))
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
        interruptedAt = nil
        pi.send(command)
        if isRunning, mode == .steer, queued.last?.mode == .steer { deliverSteerNow() }
        // A new chat's file exists once the prompt is in; learn its path now,
        // so work under way can be recorded and resumed.
        if sessionFile == nil { pi.send(["type": "get_state"]) }
    }

    public func stop() {
        pi?.send(["type": "abort"])
    }

    // MARK: Queued messages

    /// Takes a queued message back without sending it.
    public func dismissQueued(_ id: QueuedMessage.ID) {
        guard queued.contains(where: { $0.id == id }) else { return }
        queued.removeAll { $0.id == id }
        rebuildPiQueue()
    }

    /// Takes a queued message back to change it; returns it for the composer.
    public func takeQueuedForEditing(_ id: QueuedMessage.ID) -> QueuedMessage? {
        guard let item = queued.first(where: { $0.id == id }) else { return nil }
        dismissQueued(id)
        return item
    }

    /// Sends a queued message now: it steers the agent at its next step
    /// instead of waiting for the reply to finish.
    public func sendQueuedNow(_ id: QueuedMessage.ID) {
        guard let index = queued.firstIndex(where: { $0.id == id }) else { return }
        var item = queued.remove(at: index)
        item.mode = .steer
        queued.insert(item, at: 0)
        rebuildPiQueue()
        deliverSteerNow()
    }

    /// Pi can clear its queue but not drop one message, so clear it and put
    /// back what's left, in order.
    private func rebuildPiQueue() {
        guard let pi, isRunning else { return }
        pi.send(["type": "clear_queue"])
        for item in queued {
            var command: [String: Any] = [
                "type": "prompt", "message": item.text,
                "streamingBehavior": item.mode == .steer ? "steer" : "followUp",
            ]
            if !item.attachments.isEmpty {
                command["images"] = item.attachments.map {
                    ["type": "image", "data": $0.data.base64EncodedString(), "mimeType": $0.mimeType]
                }
            }
            pi.send(command)
        }
    }

    /// An edit to a message already sent: which one, and what it becomes.
    private struct PendingEdit {
        var messageID: UUID
        var userIndex: Int
        var text: String
        var images: [ImageAttachment]
        var waitingForStop: Bool
        var entryID: String?
    }
    @ObservationIgnored private var pendingEdit: PendingEdit?
    /// Set while stopping the current step so a steering message runs now;
    /// Pi keeps queued messages through that stop.
    @ObservationIgnored private var interruptingForSteer = false

    /// A steering message reaches the agent only between steps; a long tool
    /// call would hold it back. Stopping that step delivers it straight away.
    private func deliverSteerNow() {
        let toolRunning = messages.last { $0.role == .work }?.steps.contains { $0.kind != .thinking && $0.status == .running } ?? false
        guard isRunning, toolRunning else { return }
        interruptingForSteer = true
        pi?.send(["type": "abort"])
    }

    /// Rewrites a message you sent: the chat goes back to just before it
    /// and continues from the new version. Pi forks the session there, so
    /// the original conversation stays saved as its own chat.
    public func edit(_ message: ChatMessage, text: String, images: [ImageAttachment]) {
        guard let pi = awakePi, let position = messages.firstIndex(where: { $0.id == message.id }),
              messages[position].role == .user
        else { return }
        let userIndex = messages[..<position].filter { $0.role == .user }.count
        pendingEdit = PendingEdit(messageID: message.id, userIndex: userIndex, text: text, images: images,
                                  waitingForStop: isRunning)
        if isRunning {
            queued.removeAll()
            pi.send(["type": "abort"])
        } else {
            pi.send(["type": "get_fork_messages"])
        }
    }

    public func setModel(_ model: PiModel) {
        awakePi?.send(["type": "set_model", "provider": model.provider, "modelId": model.modelID])
    }

    // MARK: Sending again after a failure

    private struct Resend {
        var failureID: UUID
    }
    @ObservationIgnored private var pendingResend: Resend?

    private func appendFailure(_ text: String) {
        var message = ChatMessage(role: .error, text: text)
        message.failedModel = model
        messages.append(message)
    }

    /// Sends the message a failed reply was for again, after switching to
    /// another model if one is given. The message and the failure leave the
    /// transcript, so the new reply sits where the failed one was.
    public func sendAgain(after failure: ChatMessage, with other: PiModel? = nil) {
        guard !isRunning, messages.contains(where: { $0.id == failure.id }) else { return }
        if let other, other.id != model?.id {
            pendingResend = Resend(failureID: failure.id)
            setModel(other)
        } else {
            resendNow(Resend(failureID: failure.id))
        }
    }

    private func resendNow(_ resend: Resend) {
        guard let end = messages.firstIndex(where: { $0.id == resend.failureID }),
              let start = messages[..<end].lastIndex(where: { $0.role == .user })
        else { return }
        let original = messages[start]
        messages.removeSubrange(start...end)
        send(original.text, images: original.images.map { ImageAttachment(data: $0, mimeType: Self.mimeType(of: $0)) })
    }

    /// Enough of the common image formats to label one for the model.
    nonisolated static func mimeType(of data: Data) -> String {
        let head = [UInt8](data.prefix(12))
        if head.starts(with: [0xFF, 0xD8]) { return "image/jpeg" }
        if head.starts(with: [0x47, 0x49, 0x46]) { return "image/gif" }
        if head.count >= 12, head[0...3] == [0x52, 0x49, 0x46, 0x46], head[8...11] == [0x57, 0x45, 0x42, 0x50] { return "image/webp" }
        return "image/png"
    }

    public func setThinkingLevel(_ level: String) {
        thinkingLevel = level
        awakePi?.send(["type": "set_thinking_level", "level": level])
    }

    public func setAutoCompaction(_ enabled: Bool) {
        autoCompaction = enabled
        // Put back on waking; no need to start Pi just for this.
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
        awakePi?.send(["type": "set_session_name", "name": name])
    }

    public func close() {
        generation += 1
        catalog.unregister(self)
        pi?.shutdown()
        pi = nil
        isAsleep = false
    }

    private func handle(_ batch: [PiEvent]) {
        // Fold every text delta in the batch into one transcript mutation.
        var pendingText = ""

        func flush() {
            guard !pendingText.isEmpty else { return }
            endThinking()
            if let sentAt, timeToFirstToken == nil { timeToFirstToken = .now - sentAt }
            if let last = messages.indices.last, messages[last].isStreaming {
                messages[last].text += pendingText
                messages[last].markdown.append(pendingText)
            } else {
                messages.append(ChatMessage(role: .assistant, text: pendingText, isStreaming: true))
            }
            pendingText = ""
        }

        /// The run of steps under way, started after any text so far.
        func workIndex() -> Int {
            flush()
            if let last = messages.indices.last {
                if messages[last].role == .work { return last }
                if messages[last].role == .assistant, messages[last].isStreaming {
                    if messages[last].text.isEmpty {
                        messages.remove(at: last)
                    } else {
                        messages[last].isStreaming = false
                        messages[last].markdown.finish()
                    }
                }
            }
            messages.append(ChatMessage(role: .work, text: ""))
            return messages.count - 1
        }

        /// The step with this id, in the run under way.
        func updateStep(_ id: String, _ change: (inout WorkStep) -> Void) {
            guard let group = messages.indices.last(where: { messages[$0].role == .work }),
                  let index = messages[group].steps.lastIndex(where: { $0.id == id })
            else { return }
            change(&messages[group].steps[index])
        }

        /// The thought still under way, wherever its run sits: Pi can report
        /// a thought's end after the reply's text has started.
        func lastThinking(_ change: (inout WorkStep) -> Void) {
            guard let group = messages.indices.last(where: { messages[$0].role == .work }),
                  let index = messages[group].steps.lastIndex(where: { $0.kind == .thinking && $0.status == .running })
                      ?? messages[group].steps.lastIndex(where: { $0.kind == .thinking })
            else { return }
            change(&messages[group].steps[index])
            // Thinking that said nothing isn't worth a line.
            let step = messages[group].steps[index]
            if step.status != .running, step.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                messages[group].steps.remove(at: index)
                if messages[group].steps.isEmpty { messages.remove(at: group) }
            }
        }

        /// Text or a tool call means the thought before it is over, whether
        /// or not Pi has said so yet.
        func endThinking() {
            guard let group = messages.indices.last(where: { messages[$0].role == .work }) else { return }
            for index in messages[group].steps.indices.reversed()
            where messages[group].steps[index].kind == .thinking && messages[group].steps[index].status == .running {
                messages[group].steps[index].status = .done
                messages[group].steps[index].duration = messages[group].steps[index].startedAt.map { Date.now.timeIntervalSince($0) }
            }
        }

        for event in batch {
            switch event {
            case .textDelta(let delta):
                pendingText += delta

            case .thinkingStart:
                let group = workIndex()
                messages[group].steps.append(WorkStep(id: UUID().uuidString, kind: .thinking))

            case .thinkingDelta(let delta):
                if messages.last?.role != .work || messages.last?.steps.last?.kind != .thinking {
                    let group = workIndex()
                    messages[group].steps.append(WorkStep(id: UUID().uuidString, kind: .thinking))
                }
                lastThinking { $0.text += delta }

            case .thinkingEnd(let text):
                lastThinking { step in
                    if !text.isEmpty { step.text = text }
                    if step.status == .running {
                        step.status = .done
                        step.duration = step.startedAt.map { Date.now.timeIntervalSince($0) }
                    }
                }

            case .toolCallStart(let id, let name):
                endThinking()
                let group = workIndex()
                if !messages[group].steps.contains(where: { $0.id == id }) {
                    messages[group].steps.append(WorkStep(id: id, kind: .tool(name: name)))
                }

            case .toolCallEnd(let id, let name, let arguments), .toolStart(let id, let name, let arguments):
                let group = workIndex()
                if !messages[group].steps.contains(where: { $0.id == id }) {
                    messages[group].steps.append(WorkStep(id: id, kind: .tool(name: name)))
                }
                updateStep(id) { if !arguments.isEmpty { $0.arguments = arguments } }

            case .toolUpdate(let id, let output):
                updateStep(id) { $0.text = output }

            case .toolEnd(let id, let output, let isError, let duration):
                updateStep(id) { step in
                    step.text = output
                    step.status = isError ? .failed : .done
                    step.duration = duration ?? step.startedAt.map { Date.now.timeIntervalSince($0) }
                }

            case .assistantMessage(let text, let stopReason, let error):
                flush()
                if let last = messages.indices.last, messages[last].isStreaming {
                    if text.isEmpty {
                        messages.remove(at: last)
                    } else {
                        // Usually the final text is what streamed; then only
                        // the last block needs closing.
                        if text == messages[last].text {
                            messages[last].markdown.finish()
                        } else {
                            messages[last].text = text
                            messages[last].markdown = StreamingMarkdown(finished: text)
                        }
                        messages[last].isStreaming = false
                    }
                } else if !text.isEmpty {
                    // Text written before a tool call was already closed when
                    // the call started; only add text that isn't on screen.
                    let lastUser = messages.lastIndex { $0.role == .user } ?? -1
                    let shown = messages.indices.contains { $0 > lastUser && messages[$0].role == .assistant && messages[$0].text == text }
                    if !shown { messages.append(ChatMessage(role: .assistant, text: text)) }
                }
                // A reply you stopped yourself needs no explaining.
                if let error, stopReason != "aborted" { appendFailure(error) }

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
                // Anything still waiting was dropped, for example by Stop, unless
                // the stop was to deliver a steering message, which Pi runs next.
                if interruptingForSteer {
                    interruptingForSteer = false
                } else {
                    queued.removeAll()
                }
                // A stopped run that was in the way of an edit.
                if pendingEdit?.waitingForStop == true {
                    pendingEdit?.waitingForStop = false
                    pi?.send(["type": "get_fork_messages"])
                }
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
                    catalog.update(models)
                case .forkPoints(let points):
                    guard var edit = pendingEdit, !edit.waitingForStop else { break }
                    guard points.indices.contains(edit.userIndex) else {
                        pendingEdit = nil
                        messages.append(ChatMessage(role: .error, text: "Couldn't find that message to edit."))
                        break
                    }
                    edit.entryID = points[edit.userIndex]
                    pendingEdit = edit
                    pi?.send(["type": "fork", "entryId": points[edit.userIndex]])
                case .forked(let cancelled):
                    guard let edit = pendingEdit else { break }
                    pendingEdit = nil
                    guard !cancelled else { break }
                    // The chat now ends just before the edited message.
                    if let position = messages.firstIndex(where: { $0.id == edit.messageID }) {
                        messages.removeSubrange(position...)
                    }
                    isRunning = false
                    pi?.send(["type": "get_state"])
                    send(edit.text, images: edit.images)
                case .commands(let list):
                    // Skills first, then templates, then extension commands.
                    let rank: [PiCommand.Source: Int] = [.skill: 0, .prompt: 1, .`extension`: 2]
                    commands = list.sorted { (rank[$0.source] ?? 3, $0.title) < (rank[$1.source] ?? 3, $1.title) }
                case .model(let newModel):
                    model = newModel
                    if let resend = pendingResend {
                        pendingResend = nil
                        resendNow(resend)
                    }
                    // Each model supports its own set of thinking levels.
                    pi?.send(["type": "get_available_thinking_levels"])
                    pi?.send(["type": "get_state"])
                case .history(let history):
                    // Only fill an untouched transcript; a live chat already has its messages.
                    if messages.isEmpty { messages = Self.transcript(from: history) }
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
                        if command == "set_model", pendingResend != nil {
                            // Couldn't switch: the message stays where it was.
                            pendingResend = nil
                        }
                        appendFailure(error ?? "\(command) failed")
                        if command == "prompt" { finishRun() }
                        if command == "fork" || command == "get_fork_messages" { pendingEdit = nil }
                    }
                }

            case .thinkingLevelChanged(let level):
                thinkingLevel = level

            case .exited(let code):
                flush()
                finishRun()
                if pi != nil { status = .failed("The agent process exited (code \(code)).") }
                pi = nil
                catalog.unregister(self)
                // If it died before answering, another chat can ask.
                if !catalog.isFresh { catalog.releaseClaim() }

            case .agentStart:
                break
            }
        }
        flush()
    }

    private func finishRun() {
        isRunning = false
        sentAt = nil
        finishStreamingMessage()
        // Steps still running were stopped.
        for group in messages.indices where messages[group].role == .work {
            for index in messages[group].steps.indices where messages[group].steps[index].status == .running {
                messages[group].steps[index].status = messages[group].steps[index].kind == .thinking ? .done : .failed
            }
        }
    }

    /// A saved conversation as chat messages: text where it was written, and
    /// each run of thinking and tool calls as one `work` message between.
    public nonisolated static func transcript(from history: [HistoryMessage]) -> [ChatMessage] {
        var messages: [ChatMessage] = []
        func work() -> Int {
            if messages.last?.role != .work { messages.append(ChatMessage(role: .work, text: "")) }
            return messages.count - 1
        }
        for (position, item) in history.enumerated() {
            switch item.role {
            case .user:
                messages.append(ChatMessage(role: .user, text: item.text, images: item.images))
            case .assistant where item.failure != nil:
                // Sent again straight after failing: show it once, answered.
                let next = history[(position + 1)...].first { $0.role == .user }
                if let start = messages.lastIndex(where: { $0.role == .user }), next?.text == messages[start].text {
                    messages.removeSubrange(start...)
                } else {
                    var message = ChatMessage(role: .error, text: item.failure ?? "")
                    message.failedModel = item.failedModel
                    messages.append(message)
                }
            case .assistant:
                for part in item.parts {
                    switch part {
                    case .text(let text):
                        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            messages.append(ChatMessage(role: .assistant, text: text))
                        }
                    case .thinking(let text):
                        var step = WorkStep(id: UUID().uuidString, kind: .thinking, status: .done)
                        step.text = text
                        messages[work()].steps.append(step)
                    case .toolCall(let id, let name, let arguments):
                        var step = WorkStep(id: id, kind: .tool(name: name), status: .done)
                        step.arguments = arguments
                        messages[work()].steps.append(step)
                    }
                }
            case .toolResult:
                guard let id = item.toolCallID,
                      let group = messages.indices.last(where: { messages[$0].role == .work }),
                      let index = messages[group].steps.firstIndex(where: { $0.id == id })
                else { continue }
                messages[group].steps[index].text = item.text
                messages[group].steps[index].status = item.isError ? .failed : .done
            }
        }
        return messages
    }

    private func finishStreamingMessage() {
        if let last = messages.indices.last, messages[last].isStreaming {
            if messages[last].text.isEmpty {
                messages.remove(at: last)
            } else {
                messages[last].isStreaming = false
                messages[last].markdown.finish()
            }
        }
    }

}
