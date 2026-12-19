import AppKit
import PiKit
import SwiftUI
@testable import ReinsCore

@MainActor private var columnWidth: CGFloat { DesignValues.shared.number("chat.columnWidth") }

struct ChatWell: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    /// Kept in an object the page itself never reads, so opening the
    /// picker redraws only the composer and the click-catchers, not the
    /// whole transcript (which re-hosts and re-measures every message).
    @ViewState private var picker = PickerState()
    @ViewState private var wellHeight: CGFloat = 800
    @ViewState private var dropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            // A new chat has nothing to name yet: the greeting says it.
            WellHeader(title: chat.messages.isEmpty ? "" : chat.title) {
                EmptyView()
            } trailing: {
                IconButton(
                    systemImage: "sidebar.right",
                    label: model.panelOpen ? "Hide panel (⌘\\)" : "Show panel (⌘\\)"
                ) { model.togglePanel() }
            }

            if chat.messages.isEmpty {
                emptyState
            } else {
                transcript
                composer
            }
        }
        .coordinateSpace(.named("well"))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wellHeight = $0 }
        // Files dropped anywhere on the page go into the message: images as
        // attachments, anything else as its path for the agent to open.
        .overlay { if dropTargeted { DropHint() } }
        .animation(.easeOut(duration: 0.12), value: dropTargeted)
        .contentShape(.rect)
        .onDrop(of: [.fileURL, .image], isTargeted: $dropTargeted) { providers in
            ImageImport.load(providers) { images in
                chat.draftImages.append(contentsOf: images)
            } otherFiles: { urls in
                let paths = urls.map { $0.path.contains(" ") ? "\"\($0.path)\"" : $0.path }.joined(separator: " ")
                let draft = chat.draft
                chat.draft = draft.isEmpty || draft.hasSuffix(" ") || draft.hasSuffix("\n") ? draft + paths : draft + " " + paths
            }
            return true
        }
    }

    /// How many of the newest messages are laid out. A plain stack lays out
    /// once and then scrolls without re-measuring rows (a lazy stack keeps
    /// measuring, which stutters); capping it keeps opening a long chat fast.
    /// Earlier messages load in batches as you reach the top.
    @ViewState private var shownCount = 24
    private static let batch = 60

    @ViewState private var growingAbove = false
    @Environment(\.colorScheme) private var colorScheme

    /// Everything up to a generous cap; longer chats keep loading in batches.
    private func loadAll() {
        let target = min(chat.messages.count, 400)
        guard target > shownCount else { return }
        growingAbove = true
        shownCount = target
        DispatchQueue.main.async { growingAbove = false }
    }

    private static func steps(in messages: [ChatMessage], fold: UUID, folds: [Int: UUID]) -> [WorkStep] {
        folds.filter { $0.value == fold }.keys.sorted().flatMap { messages[$0].role == .work ? messages[$0].steps : [] }
    }

    private func loadEarlier() {
        guard chat.messages.count > shownCount else { return }
        growingAbove = true
        shownCount += Self.batch
        DispatchQueue.main.async { growingAbove = false }
    }

    /// Turns whose working-out is open, by the id of their first step.
    @ViewState private var openTurns: Set<UUID> = []

    /// For each finished turn, the messages that were working-out: every run
    /// of steps, and anything said before the last of them. They fold into
    /// one line at the first of them, so a reply opens on its answer.
    private static func workingOut(_ messages: [ChatMessage], running: Bool) -> [Int: UUID] {
        var result: [Int: UUID] = [:]
        var start = 0
        while start < messages.count {
            var end = start
            if messages[start].role == .user { end += 1 }
            while end < messages.count && messages[end].role != .user { end += 1 }
            // The turn being written stays open as it happens.
            let live = running && end == messages.count
            let body = (messages[start].role == .user ? start + 1 : start)..<end
            if !live, let lastWork = body.last(where: { messages[$0].role == .work }) {
                let folded = body.filter { $0 <= lastWork && (messages[$0].role == .work || messages[$0].role == .assistant) }
                if let first = folded.first {
                    for index in folded { result[index] = messages[first].id }
                }
            }
            start = max(end, start + 1)
        }
        return result
    }

    @ViewState private var reading = ReadingIntent()
    /// Where each laid-out row starts, for saving and finding a reading place.
    @ViewState private var rowTops = RowTops()
    /// Set once the chat has been put back where you were reading.
    @ViewState private var restoredPlace = false

    /// The place to open at, until it has been put back.
    private var placeToRestore: ReadingPosition? {
        guard !restoredPlace, let place = chat.readingPosition, place.message < chat.messages.count else { return nil }
        return place
    }

    private var transcript: some View {
        let messages = chat.messages
        let layout = TranscriptRow.layout(messages)
        let folds = Self.workingOut(messages, running: chat.isRunning)
        let restore = placeToRestore
        // Opening somewhere earlier lays out from that message down.
        let start = min(max(0, messages.count - shownCount), restore?.message ?? .max)
        let lastID = messages.last?.id
        return TranscriptScroll(version: messages.count, nearTop: start > 0 ? { loadEarlier() } : nil,
                                growingAbove: growingAbove, reading: reading, streaming: chat.isRunning,
                                rowTops: rowTops, restore: restore,
                                restored: {
                                    // Keep at least what's laid out now, so nothing above moves.
                                    shownCount = max(shownCount, messages.count - start)
                                    restoredPlace = true
                                },
                                placeChanged: { place in
                                    if chat.readingPosition != place { chat.readingPosition = place }
                                }) {
            VStack(alignment: .leading, spacing: 0) {
                if start > 0 {
                    EarlierMessages(count: start) { loadEarlier() }
                }
                ForEach(Array(messages[start...].enumerated()), id: \.element.id) { offset, message in
                    let index = start + offset
                    let row = layout[index]
                    let fold = folds[index]
                    let isFoldStart = fold != nil && (index == 0 || folds[index - 1] != fold)
                    if let fold, isFoldStart {
                        TurnFold(steps: Self.steps(in: messages, fold: fold, folds: folds), open: openTurns.contains(fold)) {
                            if openTurns.contains(fold) { openTurns.remove(fold) } else { openTurns.insert(fold) }
                        }
                        .padding(.top, row.gap)
                        .modifier(RowTop(index: index, tops: rowTops))
                    }
                    if fold == nil || openTurns.contains(fold!) {
                    Group {
                        if message.role == .work {
                            WorkGroupView(
                                message: message,
                                // Live: the newest thing in a running reply, or a
                                // tool still running (thinking can't be trusted to
                                // report its end, so it doesn't count).
                                isLive: (chat.isRunning && message.id == lastID)
                                    || message.steps.contains { $0.status == .running && $0.kind != .thinking },
                                insideTurn: fold != nil,
                                question: row.question,
                                after: row.after,
                                models: chat.availableModels
                            )
                            .equatable()
                        } else if message.role == .error {
                            FailureRow(message: message, chat: chat, isLatest: message.id == lastID)
                        } else {
                            MessageRow(message: message,
                                       showActions: row.endsTurn,
                                       // Followed by more steps: a note on the way, not the answer.
                                       isNote: message.role == .assistant && index + 1 < messages.count
                                           && messages[index + 1].role == .work,
                                       edit: message.role == .user ? { text, images in
                                chat.edit(message, text: text, images: images)
                            } : nil)
                            .equatable()
                        }
                    }
                    .modifier(TraceBranch(visible: fold != nil && message.role == .assistant))
                    .padding(.top, isFoldStart ? 10 : row.gap)
                    .modifier(TraceRail(visible: fold != nil))
                    .modifier(RowTop(index: isFoldStart ? nil : index, tops: rowTops))
                    }
                }
            }
            // Every row at its natural height, as in a SwiftUI scroll view:
            // never squeezed to fit a proposed height.
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 28)
            .padding(.top, 18)
            // Room for the last reply's copy button, which hangs below it.
            .padding(.bottom, 40)
            .frame(maxWidth: columnWidth)
            .frame(maxWidth: .infinity, alignment: .top)
            .coordinateSpace(.named(RowTop.space))
            // Hosted by AppKit, so pass on what SwiftUI would have.
            .environment(model)
            .environment(reading)
            .environment(\.colorScheme, colorScheme)
        }
        // Clicking anywhere above the composer closes the picker.
        .overlay { PickerDismissLayer(picker: picker) }
        .overlay(alignment: .bottom) {
            if reading.held {
                Button { reading.resume?() } label: {
                    Label("Latest", systemImage: "arrow.down")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 12).frame(height: 30)
                        .background(Theme.raised, in: .rect(cornerRadius: Radius.control))
                }
                .buttonStyle(PressableStyle())
                .padding(.bottom, 8)
            }
        }
        // Open on the newest few, which lay out in a frame or two, then add a
        // batch above once they're on screen, without moving the view.
        .task {
            try? await Task.sleep(for: .milliseconds(60))
            loadEarlier()
            // Then the rest, while you're not scrolling yet, so reaching the
            // top never has to load anything in the middle of a scroll.
            try? await Task.sleep(for: .milliseconds(700))
            loadAll()
        }
    }

    private var composer: some View {
        VStack(spacing: 8) {
            if let stoppedAt = chat.interruptedAt, !chat.isRunning {
                InterruptedBanner(stoppedAt: stoppedAt) {
                    chat.continueAfterInterruption()
                } dismiss: {
                    chat.interruptedAt = nil
                }
                .frame(maxWidth: columnWidth)
                .transition(.opacity)
            }
            Composer(chat: chat, pickerOpen: Bindable(picker).isOpen, large: chat.messages.isEmpty, wellHeight: wellHeight)
        }
        .animation(.snappy(duration: 0.18), value: chat.interruptedAt)
            .frame(maxWidth: columnWidth + 40)
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
            .padding(.top, 6)
    }

    /// A new chat gets a big composer, a little above the middle of the
    /// well, with the greeting set on the same column as the text you type.
    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer()
            Group {
                if case .failed(let reason) = chat.status {
                    Label(reason, systemImage: "exclamationmark.triangle")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.danger)
                } else {
                    Greeting()
                }
            }
            .frame(maxWidth: columnWidth + 40, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.bottom, 20)
            composer
            Spacer()
            // A little more room below than above.
            Spacer().frame(height: wellHeight * 0.12)
        }
        .frame(maxWidth: .infinity)
        .background { PickerDismissLayer(picker: picker) }
    }

    private static func milliseconds(_ duration: Duration) -> Int64 {
        duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000
    }
}

/// The 50 pt row at the top of a well. When the sidebar is hidden it makes
/// room for the traffic lights and offers a button to bring the sidebar back.
struct WellHeader<Detail: View, Trailing: View>: View {
    @Environment(AppModel.self) private var model
    let title: String
    @ViewBuilder var detail: () -> Detail
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 10) {
            if !model.sidebarVisible {
                IconButton(systemImage: "sidebar.left", label: "Show sidebar (⌘S)") { model.toggleSidebar() }
            }
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
            detail()
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.leading, model.sidebarVisible ? 22 : Chrome.lightsClearance)
        .padding(.trailing, 10)
        .frame(height: Chrome.headerHeight)
    }
}

private struct MessageRow: View, Equatable {
    let message: ChatMessage
    /// Whether this message shows its copy and edit buttons on hover.
    var showActions = true
    /// Said between steps, not the answer: drawn smaller and softer.
    var isNote = false
    /// For your messages: send a new version in place of this one.
    var edit: ((String, [ImageAttachment]) -> Void)?
    @ViewState private var editing = false
    @ViewState private var editText = ""
    @ViewState private var editImages: [ImageAttachment] = []
    /// The message's leading skill or command, kept as a chip while editing.
    @ViewState private var editCommand: String?
    @FocusState private var editFocused: Bool

    /// Only the message being written changes; the rest skip redrawing.
    nonisolated static func == (a: MessageRow, b: MessageRow) -> Bool {
        a.message.id == b.message.id && a.message.isStreaming == b.message.isStreaming && a.showActions == b.showActions && a.isNote == b.isNote
            && a.message.text.utf8.count == b.message.text.utf8.count && a.message.images.count == b.message.images.count
    }
    @ViewState private var hovered = false

    private func startEditing() {
        editCommand = leadingCommand?.command
        editText = sent.body
        editImages = message.images.compactMap(ImageImport.normalize)
        withAnimation(.snappy(duration: 0.18)) { editing = true }
        DispatchQueue.main.async { editFocused = true }
    }

    private func submitEdit() {
        let words = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        let servers = sent.servers
        let written = editCommand.map { "/\($0)" + (words.isEmpty ? "" : " " + words) } ?? words
        // Skills and servers named in the words keep working in the new version.
        var known: [String: MessageToken] = [:]
        for (_, token) in MessageToken.pieces(of: written, known: { MessageToken(written: $0, servers: servers) }) {
            if let token { known[token.text] = token }
        }
        let text = OutgoingMessage.compose(written, known: known)
        guard !text.isEmpty || !editImages.isEmpty else { return }
        edit?(text, editImages)
        editing = false
    }

    /// Your message, opened for changes: its words, its images (remove one,
    /// add more), and the new version replaces it from here on.
    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !editImages.isEmpty {
                AttachmentStrip(attachments: $editImages)
            }
            if let command = editCommand {
                HStack(spacing: 4) {
                    commandChip(command)
                    IconButton(systemImage: "xmark", label: "Remove \(command)", size: 22) { editCommand = nil }
                }
            }
            TextField("Message", text: $editText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: DesignValues.shared.textSize))
                .lineSpacing(3)
                .lineLimit(1...14)
                .focused($editFocused)
                .onSubmit(submitEdit)
                .onKeyPress(.escape) { editing = false; return .handled }
            HStack(spacing: 6) {
                IconButton(systemImage: "photo.badge.plus", label: "Add images", size: 28) {
                    editImages += ImageImport.choose()
                }
                Text("The chat continues from the new version. The original stays in its own chat.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("Cancel") { withAnimation(.snappy(duration: 0.18)) { editing = false } }
                    .buttonStyle(PressableStyle())
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .hoverHighlight(radius: Radius.row)
                Button(action: submitEdit) {
                    Label("Send", systemImage: "arrow.up")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.well)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Theme.text, in: .rect(cornerRadius: Radius.row, style: .continuous))
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(12)
        .background(Theme.raised, in: .rect(cornerRadius: Radius.well, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.well, style: .continuous).strokeBorder(Theme.ink.opacity(0.08)))
    }

    /// A message that started with a skill or command shows it as a chip,
    /// with the rest of the words in the bubble.
    private var sent: OutgoingMessage.Read { OutgoingMessage.read(message.text) }
    private var leadingCommand: (command: String, rest: String)? {
        let sent = sent
        return sent.leadingCommand.map { ($0, sent.body) }
    }

    private func commandChip(_ name: String) -> some View {
        let isSkill = name.hasPrefix("skill:")
        return HStack(spacing: 6) {
            Image(systemName: isSkill ? "book.closed" : "terminal")
                .font(.system(size: 11, weight: .medium))
            Text(isSkill ? String(name.dropFirst(6)) : name)
                .font(.system(size: 12.5, weight: .medium))
        }
        .foregroundStyle(Theme.secondary)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(Theme.ink.opacity(0.06), in: .rect(cornerRadius: Radius.row, style: .continuous))
        .help(isSkill ? "Ran the \(name.dropFirst(6)) skill" : "Ran /\(name)")
    }

    private var bubbleText: String { sent.body }

    private var userBubble: some View {
        OutgoingMessage.text(bubbleText, servers: sent.servers)
            .textSelection(.enabled)
            .font(.system(size: DesignValues.shared.number("chat.textSize")))
            .foregroundStyle(Theme.body)
            .lineSpacing(3)
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
            .background(Theme.bubble, in: .rect(cornerRadius: Radius.composer, style: .continuous))
    }

    /// Space between two blocks of a reply: clearly more between paragraphs
    /// than between the lines inside one, and less between list items, so
    /// the eye sees paragraphs and lists as units.
    private static func gap(after previous: MarkdownBlock, before block: MarkdownBlock, note: Bool) -> CGFloat {
        if note { return 8 }
        func isItem(_ b: MarkdownBlock) -> Bool {
            switch b.kind { case .bullet, .ordered: true; default: false }
        }
        if isItem(previous) && isItem(block) { return 10 }
        if case .heading = block.kind { return 24 }
        if case .heading = previous.kind { return 8 }
        return 18
    }

    var body: some View {
        switch message.role {
        case .user:
            if editing {
                editor
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.leading, 60)
            } else {
                VStack(alignment: .trailing, spacing: 8) {
                    if !message.images.isEmpty {
                        MessageImages(images: message.images)
                    }
                    if let command = leadingCommand?.command {
                        commandChip(command)
                    }
                    if !bubbleText.isEmpty {
                        userBubble
                            .contextMenu {
                                Button { copyToPasteboard(message.text) } label: { Label("Copy", systemImage: "doc.on.doc") }
                            }
                            .menuIcons()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 90)
                .contentShape(.rect)
                .onHover { hovered = $0 }
                // The buttons hang in the gap below, taking no room.
                .overlay(alignment: .bottomTrailing) {
                    if edit != nil {
                        HStack(spacing: 2) {
                            IconButton(systemImage: "doc.on.doc", label: "Copy message", size: 26) { copyToPasteboard(message.text) }
                            IconButton(systemImage: "pencil", label: "Edit message", size: 26) { startEditing() }
                        }
                        .opacity(hovered ? 1 : 0)
                        .onHover { if $0 { hovered = true } }
                        .offset(y: 29)
                    }
                }
            }

        case .assistant:
            VStack(alignment: .leading, spacing: 0) {
                if message.text.isEmpty {
                    LiveSpinner(size: 13)
                        .padding(.vertical, 4)
                        .accessibilityLabel("Waiting for the first token")
                } else {
                    // Finished blocks never change, so only the block still
                    // being written redraws as text arrives.
                    let blocks = message.markdown.blocks
                    ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                        MarkdownBlockView(block: block, isLast: message.isStreaming && block.id == blocks.last?.id)
                            .equatable()
                            .padding(.top, index == 0 ? 0 : Self.gap(after: blocks[index - 1], before: block, note: isNote))
                    }
                }
            }
            .environment(\.proseNote, isNote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onHover { hovered = $0 }
            // Only the end of a reply has a copy button, and it hangs in the
            // gap below instead of pushing the next message down.
            .overlay(alignment: .bottomLeading) {
                if showActions && !message.isStreaming && !message.text.isEmpty {
                    IconButton(systemImage: "doc.on.doc", label: "Copy reply", size: 26) {
                        copyToPasteboard(message.text)
                    }
                    .opacity(hovered ? 1 : 0)
                    .onHover { if $0 { hovered = true } }
                    .offset(x: -6, y: 29)
                }
            }

        case .work:
            EmptyView()

        case .error:
            Label(message.text, systemImage: "exclamationmark.triangle")
                .font(.system(size: 13))
                .foregroundStyle(Theme.danger)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct ProseNoteKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Text the agent writes between steps, a note to itself rather than the answer.
    var proseNote: Bool {
        get { self[ProseNoteKey.self] }
        set { self[ProseNoteKey.self] = newValue }
    }
}

private struct ProseStyle: ViewModifier {
    @Environment(\.proseNote) private var note

    func body(content: Content) -> some View {
        let size = DesignValues.shared.number("chat.textSize")
        content
            .font(.system(size: note ? size - 2 : size))
            .foregroundStyle(note ? Theme.note : Theme.body)
            .lineSpacing(note ? 5 : DesignValues.shared.number("chat.lineSpacing"))
            .textSelection(.enabled)
            .tint(Theme.text)
    }
}

private struct CodeBlock: View {
    let language: String
    let code: String
    @ViewState private var copied = false
    @ViewState private var copyHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.tertiary)
                Spacer()
                Button {
                    copyToPasteboard(code)
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11.5))
                        .foregroundStyle(copyHovered || copied ? Theme.text : Theme.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .hoverFill(copyHovered)
                        .contentTransition(.symbolEffect(.replace))
                }
                .onHover { copyHovered = $0 }
                .buttonStyle(PressableStyle())
            }
            .padding(.horizontal, 12)
            .frame(height: 32)

            // Long lines wrap rather than scrolling sideways: a scroll area here
            // would catch the chat's scrolling whenever the pointer is over it.
            Text(code)
                .font(.system(size: DesignValues.shared.textSize - 2, design: .monospaced))
                .foregroundStyle(Theme.body)
                .lineSpacing(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
        .background(Theme.code, in: .rect(cornerRadius: Radius.control, style: .continuous))
    }
}

@MainActor
private func copyToPasteboard(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
}

/// Whether the model picker is open, shared by the composer and the
/// layers that close it.
@Observable @MainActor final class PickerState {
    var isOpen = false
}

/// An invisible layer that closes the picker when clicked, there only while it's open.
private struct PickerDismissLayer: View {
    let picker: PickerState

    var body: some View {
        if picker.isOpen {
            Color.black.opacity(0.001).onTapGesture { picker.isOpen = false }
        }
    }
}

private struct Composer: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    @Binding var pickerOpen: Bool
    @Environment(\.colorScheme) private var colorScheme
    /// How many times the picker has opened, so it starts afresh each time.
    @ViewState private var pickerOpens = 0
    /// The empty-chat composer: taller, with controls along its bottom edge.
    /// It sits mid-window, so the picker opens below it instead of above.
    var large = false
    var wellHeight: CGFloat = 800
    @ViewState private var frameInWell: CGRect = .zero
    /// Opens towards whichever side of the composer has more room.
    private var opensUpward: Bool { frameInWell.minY > wellHeight - frameInWell.maxY }
    private var roomForPanel: CGFloat {
        (opensUpward ? frameInWell.minY : wellHeight - frameInWell.maxY) - 18
    }
    /// The draft lives on the chat, so it outlasts this view.
    private var draft: String {
        get { chat.draft }
        nonmutating set { chat.draft = newValue }
    }
    @ViewState private var composerHeight: CGFloat = 44
    @ViewState private var sendHovered = false
    private var attachments: [ImageAttachment] {
        get { chat.draftImages }
        nonmutating set { chat.draftImages = newValue }
    }
    @ViewState private var paste = PasteMonitor()
    @ViewState private var fieldControl = TokenFieldController()
    @ViewState private var focused = false
    /// The word at the cursor when it starts with / or @, which opens the
    /// menu of things to point at; and the word the menu was closed for.
    @ViewState private var caretWord: String?
    @ViewState private var menuHighlight = 0
    @ViewState private var menuDismissed: String?

    private var servers: [McpServers.Server] { McpServers.load(folder: model.preferences.workingDirectory) }

    /// Every token this chat knows, by how it's written.
    private var knownTokens: [String: MessageToken] {
        var known: [String: MessageToken] = [:]
        for command in chat.commands { known["/" + command.name] = MessageToken(command) }
        for server in servers { known["@" + server.name] = MessageToken(server: server.name, detail: server.detail) }
        return known
    }

    private var menuQuery: String? {
        guard let word = caretWord, word != menuDismissed else { return nil }
        return word
    }

    /// What the word at the cursor can become: skills and commands after a
    /// slash, MCP servers after an @. Names that start with what's typed
    /// come first, then ones that contain it.
    private var menuMatches: [MessageToken] {
        guard let word = menuQuery, let lead = word.first else { return [] }
        let query = word.dropFirst().lowercased()
        let used = draft
        let available: [MessageToken] = lead == "/"
            ? chat.commands.map(MessageToken.init).filter { !used.contains($0.text + " ") }
            : servers.map { MessageToken(server: $0.name, detail: $0.detail) }.filter { !used.contains($0.text + " ") }
        guard !query.isEmpty else { return available }
        let bare = { (token: MessageToken) in String(token.text.dropFirst()).lowercased() }
        let starts = available.filter { $0.title.lowercased().hasPrefix(query) || bare($0).hasPrefix(query) }
        let contains = available.filter { token in
            !starts.contains(token) && (bare(token).contains(query) || token.detail.lowercased().contains(query))
        }
        return starts + contains
    }

    private var menuOpen: Bool { menuQuery != nil && !menuMatches.isEmpty }

    private func pick(_ token: MessageToken) {
        fieldControl.insert(token)
        menuHighlight = 0
    }

    private func menuKey(_ key: PasteMonitor.Key) -> Bool {
        guard menuOpen else { return false }
        let matches = menuMatches
        switch key {
        case .up: menuHighlight = max(0, menuHighlight - 1)
        case .down: menuHighlight = min(matches.count - 1, menuHighlight + 1)
        case .enter, .tab: pick(matches[min(menuHighlight, matches.count - 1)])
        case .escape: menuDismissed = caretWord
        }
        return true
    }

    private func focusSoon() {
        DispatchQueue.main.async { fieldControl.focus() }
    }

    var body: some View {
        // One box everywhere: what you write on top, then the add button,
        // the model and send along the bottom. A new chat starts it taller.
        VStack(alignment: .leading, spacing: 4) {
            QueuedStrip(chat: chat)
            if !attachments.isEmpty {
                AttachmentStrip(attachments: Bindable(chat).draftImages, warning: imageWarning)
                    .padding(.horizontal, 6)
                    .padding(.top, 6)
            }
            field(size: DesignValues.shared.textSize, lines: large ? 2...12 : 1...10)
                .padding(.horizontal, 8)
                .padding(.top, large ? 8 : 4)
            HStack(spacing: 6) {
                addMenu
                Spacer(minLength: 0)
                HarnessChip(chat: chat)
                // Counts each opening along with it, so the kept panel
                // starts afresh in the same update that shows it.
                ModelPickerButton(chat: chat, isOpen: Binding {
                    pickerOpen
                } set: { open in
                    if open, !pickerOpen { pickerOpens += 1 }
                    pickerOpen = open
                })
                actionButton
            }
        }
        .padding(10)
        // A step up from the page, no border; a faint edge only while typing.
        .background(Theme.composer, in: .rect(cornerRadius: Radius.composer, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.composer, style: .continuous)
                .strokeBorder(Theme.ink.opacity(focused ? 0.06 : 0))
        )
        .animation(.easeOut(duration: 0.15), value: focused)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { composerHeight = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("well")) } action: { frameInWell = $0 }
        // In a window of its own, so opening it doesn't redraw the page.
        .background {
            FloatingPanel(isOpen: $pickerOpen, upward: opensUpward, trailingInset: 48, content:
                ModelPanel(
                    models: chat.availableModels,
                    current: chat.model,
                    thinkingLevels: chat.thinkingLevels,
                    thinkingLevel: chat.thinkingLevel,
                    pickModel: { option in
                        chat.setModel(option)
                        // New chats on this harness start on the model picked last.
                        model.rememberModel(option.id, for: chat.harness)
                        model.preferences.noteRecent(option.id)
                    },
                    pickThinking: { level in
                        chat.setThinkingLevel(level)
                        model.preferences.agent.thinking = level
                    },
                    connect: { provider, key in
                        try ProviderAccounts.connect(provider, apiKey: key)
                        // An untouched chat restarts so the new models show up at once.
                        if chat.messages.isEmpty { model.reloadAgent() }
                    },
                    maxHeight: roomForPanel,
                    favourites: model.preferences.favouriteModels,
                    recents: model.preferences.recentModels,
                    toggleFavourite: { model.preferences.toggleFavourite($0.id) },
                    opened: pickerOpens,
                    close: { pickerOpen = false }
                )
                .environment(model)
                .environment(\.colorScheme, colorScheme)
            )
        }
        .overlay(alignment: opensUpward ? .bottomLeading : .topLeading) {
            if menuOpen {
                SlashMenu(tokens: menuMatches, highlighted: min(menuHighlight, menuMatches.count - 1),
                          maxHeight: min(320, roomForPanel)) { pick($0) }
                    .offset(y: opensUpward ? -(composerHeight + 6) : composerHeight + 6)
                    .transition(.opacity)
            }
        }
        .onChange(of: menuQuery) { _, _ in menuHighlight = 0 }
        .animation(.snappy(duration: 0.12), value: menuOpen)
        .animation(.snappy(duration: 0.16), value: pickerOpen)
        .animation(.snappy(duration: 0.18), value: attachments.count)
        .onAppear {
            focusSoon()
            paste.install { add($0) }
            paste.onCommandReturn = { send(.steer) }
            paste.onKey = { menuKey($0) }
            if !model.pendingAttachments.isEmpty {
                attachments += model.pendingAttachments
                model.pendingAttachments = []
            }
        }
        .onDisappear { paste.remove() }
                // Opening or switching to a chat puts the cursor in the box, ready
        // to type. Deferred a tick so it wins over the sidebar click.
        .onChange(of: chat.id) { _, _ in focusSoon() }
        .onChange(of: large) { _, _ in focusSoon() }
        .task { focusSoon() }
        .onChange(of: pickerOpen) { _, open in
            if !open { focusSoon() }
        }
    }

    private func add(_ images: [ImageAttachment]) {
        attachments.append(contentsOf: images)
        focusSoon()
    }

    /// Shown when the chosen model can't look at images.
    private var imageWarning: String? {
        guard let current = chat.model, !current.input.contains("image") else { return nil }
        return "\(ModelPanel.shortName(current)) can't read images. Pick a model marked Images."
    }

    private var canSend: Bool {
        !trimmedDraft.isEmpty || (!attachments.isEmpty && imageWarning == nil)
    }

    private func field(size: CGFloat, lines: ClosedRange<Int>) -> some View {
        let known = knownTokens
        return TokenField(
            text: Bindable(chat).draft,
            placeholder: placeholder,
            fontSize: size,
            minLines: lines.lowerBound,
            maxLines: lines.upperBound,
            known: { known[$0] },
            knownVersion: known.count,
            controller: fieldControl,
            onFocus: { focused = $0; paste.isFocused = $0 },
            onCaretWord: { caretWord = $0 },
            onSubmit: { send(.queue) }
        )
    }

    private var addMenu: some View {
        Menu {
            Group {
                Button { add(ImageImport.choose()) } label: { Label("Attach Images…", systemImage: "photo.on.rectangle") }
            }
            .menuIcons()
            // Per-chat agent settings; they used to sit along the foot of
            // the model picker.
            Divider()
            Group {
                Toggle(isOn: Binding(get: { chat.autoCompaction }, set: { chat.setAutoCompaction($0) })) {
                    Label("Compact Long Chats", systemImage: "rectangle.compress.vertical")
                }
                .help("Summarise the start of a long chat so it keeps fitting")
                Toggle(isOn: Binding(get: { chat.autoRetry }, set: { chat.setAutoRetry($0) })) {
                    Label("Retry When Busy", systemImage: "arrow.clockwise")
                }
                .help("Try again when the provider is overloaded")
            }
            .menuIcons()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .frame(width: 32, height: 32)
                .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .hoverHighlight(radius: Radius.control)
        .fixedSize()
        .accessibilityLabel("Add")
    }

    private var placeholder: String {
        if chat.isRunning { return "Queue a message, or ⌘↩ to steer" }
        // The model is named on the button beside the field, so keep this short.
        return chat.messages.isEmpty ? "Ask anything, or drop in a document" : "Reply"
    }

    @ViewBuilder private var actionButton: some View {
        if chat.isRunning && trimmedDraft.isEmpty && attachments.isEmpty {
            Button(action: chat.stop) {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(Theme.window)
                    .frame(width: 11, height: 11)
                    .frame(width: 32, height: 32)
                    .background(Theme.text, in: .rect(cornerRadius: Radius.control, style: .continuous))
            }
            .buttonStyle(PressableStyle())
            .help("Stop (⌘.)")
            .keyboardShortcut(".", modifiers: .command)
            .accessibilityLabel("Stop")
        } else {
            Button { send(.queue) } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(canSend ? Theme.window : Theme.tertiary)
                    .frame(width: 32, height: 32)
                    .background(
                        canSend ? (sendHovered ? Theme.ink : Theme.text) : Theme.control,
                        in: .rect(cornerRadius: Radius.control, style: .continuous)
                    )
                    .scaleEffect(sendHovered && canSend ? 1.06 : 1)
                    .animation(.spring(response: 0.25, dampingFraction: 0.7), value: sendHovered)
                    .animation(.easeOut(duration: 0.15), value: canSend)
            }
            .onHover { sendHovered = $0 }
            .buttonStyle(PressableStyle())
            .disabled(!canSend)
            .help(chat.isRunning ? "Queue (↩) · Steer now (⌘↩)" : "Send")
            .accessibilityLabel(chat.isRunning ? "Queue" : "Send")
        }
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Return queues behind a running reply; ⌘Return steers it now. With
    /// nothing running, both just send.
    private func send(_ mode: ChatSession.SendMode) {
        guard canSend else { return }
        let text = OutgoingMessage.compose(trimmedDraft, known: knownTokens)
        // Images go only to models that can read them.
        chat.send(text, images: imageWarning == nil ? attachments : [], mode: mode)
        draft = ""
        attachments = []
    }
}


/// Two lines above the new-chat composer: a greeting for the time of day,
/// then the question, a step quieter.
private struct Greeting: View {
    @ViewState private var now = Date()

    private var salutation: String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<12: "Good morning."
        case 12..<17: "Good afternoon."
        default: "Good evening."
        }
    }

    var body: some View {
        let dark = Appearance.shared.isDark
        VStack(alignment: .leading, spacing: 1) {
            Text(salutation)
                .foregroundStyle(Theme.body)
            Text("What are we working on?")
                .foregroundStyle(dark ? Color(red: 0x6A / 255, green: 0x66 / 255, blue: 0x5F / 255) : Theme.tertiary)
        }
        .font(.system(size: 34, weight: .regular))
        .tracking(-0.85)
        .lineSpacing(0)
        .task {
            // Morning turns to afternoon while the window is open.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                now = Date()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Messages waiting for Pi to take them: queued ones go after the reply,
/// steering ones at its next step.
private struct QueuedStrip: View {
    let chat: ChatSession
    private var queued: [QueuedMessage] { chat.queued }

    /// Back into the composer to change, ahead of anything already there.
    private func edit(_ item: QueuedMessage) {
        guard let taken = chat.takeQueuedForEditing(item.id) else { return }
        chat.draft = chat.draft.isEmpty ? taken.text : taken.text + "\n" + chat.draft
        chat.draftImages = taken.attachments + chat.draftImages
    }

    var body: some View {
        if !queued.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(queued) { item in
                    HStack(spacing: 8) {
                        Image(systemName: item.mode == .steer ? "arrow.turn.down.right" : "clock")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(item.mode == .steer ? Theme.live : Theme.secondary)
                            .frame(width: 14)
                        Text(item.mode == .steer ? "Steering" : "Queued")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondary)
                        Text(item.text.isEmpty ? "Image" : item.text)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.nav)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        if item.mode != .steer {
                            QueuedAction(icon: "arrow.up", label: "Send now") { chat.sendQueuedNow(item.id) }
                        }
                        QueuedAction(icon: "pencil", label: "Edit") { edit(item) }
                        QueuedAction(icon: "xmark", label: "Dismiss") { chat.dismissQueued(item.id) }
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 3)
                    .frame(height: 28)
                    .background(Theme.ink.opacity(0.04), in: .rect(cornerRadius: Radius.row, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 4)
            .animation(.snappy(duration: 0.18), value: queued.map(\.id))
        }
    }
}

/// A small labelled action on a queued message: send now, edit, dismiss.
private struct QueuedAction: View {
    let icon: String
    let label: String
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 9.5, weight: .semibold))
                if label == "Send now" { Text(label).font(.system(size: 11.5, weight: .medium)) }
            }
            .foregroundStyle(hovered ? Theme.text : Theme.secondary)
            .padding(.horizontal, label == "Send now" ? 7 : 0)
            .frame(minWidth: 22, minHeight: 22)
            .background(hovered ? Theme.hover : .clear, in: .rect(cornerRadius: Radius.mark, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct StreamingInk: View {
    let text: AttributedString
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var batches: [(end: Int, time: Date)] = []
    @ViewState private var settled = 0

    var body: some View {
        let length = text.characters.count
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: batches.isEmpty)) { context in
            Text(tinted(at: context.date, length: length))
        }
        .task(id: length) {
            guard !reduceMotion else { return }
            let now = Date()
            if length < (batches.last?.end ?? settled) {
                batches.removeAll()
                settled = length
            }
            while let first = batches.first, now.timeIntervalSince(first.time) >= 0.21 {
                settled = first.end
                batches.removeFirst()
            }
            batches.append((length, now))
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            settled = length
            batches.removeAll()
        }
    }

    private func tinted(at date: Date, length: Int) -> AttributedString {
        guard !reduceMotion else { return text }
        var result = text
        var offset = min(settled, length)
        var start = result.characters.index(result.startIndex, offsetBy: offset)
        for batch in batches + [(length, date)] where offset < length {
            let next = min(length, batch.end)
            guard next > offset else { continue }
            let end = result.characters.index(start, offsetBy: next - offset)
            let age = max(0, date.timeIntervalSince(batch.time))
            if age < 0.21 {
                result[start..<end].foregroundColor = Theme.body.opacity(0.54 + 0.46 * age / 0.21)
            }
            offset = next
            start = end
        }
        return result
    }
}

/// One markdown block. Equatable, so SwiftUI skips it when it hasn't changed.
private struct MarkdownBlockView: View, Equatable {
    let block: MarkdownBlock
    @Environment(ReadingIntent.self) private var reading
    let isLast: Bool
    @Environment(\.proseNote) private var note

    nonisolated static func == (a: MarkdownBlockView, b: MarkdownBlockView) -> Bool {
        a.block == b.block && a.isLast == b.isLast
    }

    /// Bold in a reply is drawn by brightness more than weight: medium, in
    /// near-white against the quieter body, so a paragraph with several bold
    /// phrases stays even instead of blotchy.
    private func softened(_ text: AttributedString) -> AttributedString {
        let size = DesignValues.shared.number("chat.textSize") - (note ? 2 : 0)
        var text = text
        for run in text.runs {
            // Inline code is a size down and a step quieter: SF Mono at full
            // size reads larger and louder than the rounded text around it.
            if let intent = run.inlinePresentationIntent, intent.contains(.code) {
                let strong = intent.contains(.stronglyEmphasized)
                text[run.range].inlinePresentationIntent = nil
                text[run.range].font = .system(size: size - 1.5, weight: strong ? .medium : .regular, design: .monospaced)
                text[run.range].foregroundColor = strong ? Theme.ink.opacity(0.94) : Theme.nav
                continue
            }
            guard let intent = run.inlinePresentationIntent, intent.contains(.stronglyEmphasized) else { continue }
            var rest = intent
            rest.remove(.stronglyEmphasized)
            text[run.range].inlinePresentationIntent = rest.isEmpty ? nil : rest
            let font = Font.system(size: size, weight: .medium)
            text[run.range].font = rest.contains(.emphasized) ? font.italic() : font
            text[run.range].foregroundColor = note ? Theme.body : Theme.ink.opacity(0.94)
        }
        return text
    }

    var body: some View {
        switch block.kind {
        case .paragraph:
            prose(block.inline)
        case .heading(let level):
            Text(block.inline)
                .font(.system(size: DesignValues.shared.textSize + [5.5, 3, 1.5, 0.5, 0, 0][min(level, 6) - 1], weight: .semibold))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
                .padding(.top, level <= 2 ? 6 : 2)
        case .bullet(let indent):
            item(marker: indent == 0 ? "•" : "◦", indent: indent)
        case .ordered(let indent, let number):
            item(marker: number + ".", indent: indent)
        case .quote:
            // Usually a draft to send: set in a box of its own, with Copy.
            DraftBlock(text: block.inline) { prose(block.inline) }
        case .code(let language):
            CodeBlock(language: language, code: block.source)
        case .table:
            table
        case .rule:
            Rectangle().fill(Theme.hairline).frame(height: 1).padding(.vertical, 6)
        }
    }

    private func prose(_ text: AttributedString) -> some View {
        let text = softened(text)
        return Group {
            if isLast {
                StreamingInk(text: text)
            } else {
                Text(text)
            }
        }
        .modifier(ProseStyle())
        .onContinuousHover { phase in
            switch phase {
            case .active: reading.overText()
            case .ended: reading.cancel()
            }
        }
    }

    private func item(marker: String, indent: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(marker)
                .font(.system(size: DesignValues.shared.number("chat.textSize")))
                .foregroundStyle(Theme.secondary)
                .frame(minWidth: 12, alignment: .leading)
            prose(block.inline)
        }
        .padding(.leading, 2 + CGFloat(indent) * 18)
    }

    /// No box: a quiet header over one hairline, and columns of figures
    /// lined up on the right with even-width digits.
    private var table: some View {
        let rows = block.rows
        let numeric = Self.numericColumns(rows)
        return Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, cells in
                GridRow {
                    ForEach(Array(cells.enumerated()), id: \.offset) { column, cell in
                        Text(cell)
                            .font(.system(size: DesignValues.shared.textSize - (index == 0 ? 2 : 1.5),
                                          weight: index == 0 ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(index == 0 ? Theme.secondary : Theme.body)
                            .gridColumnAlignment(numeric.contains(column) ? .trailing : .leading)
                            .padding(.vertical, index == 0 ? 8 : 6)
                    }
                }
                if index == 0 {
                    Rectangle().fill(Theme.hairline).frame(height: 1).gridCellUnsizedAxes(.horizontal)
                }
            }
        }
        .textSelection(.enabled)
        .padding(.vertical, 2)
    }

    /// Columns where every body cell is a figure: $8,400, 12%, 3.5, Included.
    private static func numericColumns(_ rows: [[AttributedString]]) -> Set<Int> {
        guard rows.count > 1 else { return [] }
        let width = rows.map(\.count).max() ?? 0
        return Set((1..<max(width, 1)).filter { column in
            rows.dropFirst().allSatisfy { cells in
                guard column < cells.count else { return true }
                let text = String(cells[column].characters).trimmingCharacters(in: .whitespaces)
                return text.isEmpty || text.range(of: #"^[-+~≈]?[$€£¥]?\s?[\d.,]+\s?(%|[kKmMbB]|x)?$"#, options: .regularExpression) != nil
            }
        })
    }
}

/// A quoted block in a reply, usually a draft to send: on a sheet a step up
/// from the page, with a Copy button.
private struct DraftBlock<Content: View>: View {
    let text: AttributedString
    @ViewBuilder var content: () -> Content
    @ViewState private var copied = false
    @ViewState private var copyHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Spacer()
                Button {
                    copyToPasteboard(String(text.characters))
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11.5))
                        .foregroundStyle(copyHovered || copied ? Theme.text : Theme.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .hoverFill(copyHovered)
                        .contentTransition(.symbolEffect(.replace))
                }
                .onHover { copyHovered = $0 }
                .buttonStyle(PressableStyle())
            }
            content()
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 14)
        .background(Theme.code, in: .rect(cornerRadius: Radius.control + 2, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.control + 2, style: .continuous).strokeBorder(Theme.ink.opacity(0.05)))
    }
}

/// One quiet line standing in for a finished turn's working-out: its
/// thoughts, its steps and what was said between them. Click to open.
private struct TurnFold: View {
    @Environment(\.holdTranscript) private var holdTranscript
    let steps: [WorkStep]
    let open: Bool
    let toggle: () -> Void
    @ViewState private var hovered = false

    private var label: String {
        let tools = steps.filter { $0.kind != .thinking }.count
        if tools == 0 { return "Thought it through" }
        return tools == 1 ? "Worked through 1 step" : "Worked through \(tools) steps"
    }

    var body: some View {
        Button {
            holdTranscript()
            toggle()
        } label: {
            HStack(spacing: 8) {
                Text(label)
                    .font(.system(size: 12.5))
                    .foregroundStyle(hovered ? Theme.body : Theme.meta)
                if let time = StepText.totalTime(steps) {
                    Text("· \(time)")
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(Theme.tertiary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(hovered ? Theme.secondary : Theme.tertiary)
                    .rotationEffect(.degrees(open ? 90 : 0))
            }
            .frame(height: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .modifier(HandCursor())
        .accessibilityHint(open ? "Hides the working-out" : "Shows the working-out")
    }
}

/// Shown over the whole page while files are dragged over it.
private struct DropHint: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.well, style: .continuous)
                .fill(Theme.well.opacity(0.55))
            RoundedRectangle(cornerRadius: Radius.well - 6, style: .continuous)
                .strokeBorder(Theme.text.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .padding(6)
            VStack(spacing: 10) {
                Image(systemName: "paperclip")
                    .font(.system(size: 22, weight: .medium))
                Text("Drop to add to your message")
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundStyle(Theme.text)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

// MARK: Slash menu

/// What the word at the cursor can turn into: skills, prompt templates and
/// extension commands after a slash, MCP servers after an @.
private struct SlashMenu: View {
    let tokens: [MessageToken]
    let highlighted: Int
    let maxHeight: CGFloat
    let pick: (MessageToken) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(tokens.enumerated()), id: \.element.id) { index, token in
                        SlashRow(token: token, isHighlighted: index == highlighted) { pick(token) }
                            .id(token.id)
                    }
                }
                .padding(5)
            }
            .scrollIndicators(.never)
            .onChange(of: highlighted) { _, index in
                guard tokens.indices.contains(index) else { return }
                proxy.scrollTo(tokens[index].id)
            }
        }
        .frame(width: 440)
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.panel, in: .rect(cornerRadius: Radius.well, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.well, style: .continuous).strokeBorder(Theme.ink.opacity(0.08)))
        .shadow(color: .black.opacity(0.3), radius: 6, y: 2)
        .shadow(color: .black.opacity(0.3), radius: 24, y: 12)
    }
}

private struct SlashRow: View {
    let token: MessageToken
    let isHighlighted: Bool
    let pick: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: pick) {
            HStack(spacing: 10) {
                Image(systemName: token.icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isHighlighted || hovered ? Theme.text : Theme.secondary)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(token.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    if !token.detail.isEmpty {
                        Text(token.detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Text(token.kindName)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 10)
            .frame(height: token.detail.isEmpty ? 32 : 42)
            .background(isHighlighted || hovered ? Theme.hover : .clear,
                        in: .rect(cornerRadius: Radius.row, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

/// The top of a long chat. Earlier messages load as you scroll near the top;
/// this also loads them on a click.
private struct EarlierMessages: View {
    let count: Int
    let load: () -> Void

    var body: some View {
        Button(action: load) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up").font(.system(size: 10, weight: .semibold))
                Text("\(count) earlier messages")
            }
            .font(.system(size: 12))
            .foregroundStyle(Theme.tertiary)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .hoverHighlight()
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 18)
    }
}

/// Work that was cut off when Reins closed, too long ago to pick up on its
/// own: one quiet line above the composer, with a way to carry on.
private struct InterruptedBanner: View {
    let stoppedAt: Date
    let resume: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "pause.circle")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.secondary)
            Text("Stopped when Reins closed")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Text(stoppedAt, format: .relative(presentation: .named))
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.tertiary)
            Spacer(minLength: 8)
            Button(action: resume) {
                Label("Continue", systemImage: "play.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.well)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Theme.text, in: .rect(cornerRadius: Radius.row, style: .continuous))
            }
            .buttonStyle(PressableStyle())
            IconButton(systemImage: "xmark", label: "Dismiss", size: 26, action: dismiss)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(height: 36)
        .background(Theme.raised.opacity(0.7), in: .rect(cornerRadius: Radius.control, style: .continuous))
    }
}
