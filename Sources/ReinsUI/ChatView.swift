import AppKit
import PiKit
import SwiftUI
@testable import ReinsCore

@MainActor private var columnWidth: CGFloat { DesignValues.shared.number("chat.columnWidth") }

struct ChatWell: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    @ViewState private var pickerOpen = false
    @ViewState private var wellHeight: CGFloat = 800
    @ViewState private var dropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            WellHeader(title: chat.title) {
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

    private func loadEarlier() {
        guard chat.messages.count > shownCount else { return }
        growingAbove = true
        shownCount += Self.batch
        DispatchQueue.main.async { growingAbove = false }
    }

    private var transcript: some View {
        let messages = chat.messages
        let layout = TranscriptRow.layout(messages)
        let start = max(0, messages.count - shownCount)
        let lastID = messages.last?.id
        return TranscriptScroll(version: messages.count, nearTop: start > 0 ? { loadEarlier() } : nil, growingAbove: growingAbove) {
            VStack(alignment: .leading, spacing: 0) {
                if start > 0 {
                    EarlierMessages(count: start) { loadEarlier() }
                }
                ForEach(Array(messages[start...].enumerated()), id: \.element.id) { offset, message in
                    let index = start + offset
                    let row = layout[index]
                    Group {
                        if message.role == .work {
                            WorkGroupView(
                                message: message,
                                // Live: the newest thing in a running reply, or a
                                // tool still running (thinking can't be trusted to
                                // report its end, so it doesn't count).
                                isLive: (chat.isRunning && message.id == lastID)
                                    || message.steps.contains { $0.status == .running && $0.kind != .thinking },
                                question: row.question,
                                after: row.after,
                                models: chat.availableModels
                            )
                            .equatable()
                        } else {
                            MessageRow(message: message,
                                       showActions: row.endsTurn,
                                       edit: message.role == .user ? { text, images in
                                chat.edit(message, text: text, images: images)
                            } : nil)
                            .equatable()
                        }
                    }
                    .padding(.top, row.gap)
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
            // Hosted by AppKit, so pass on what SwiftUI would have.
            .environment(model)
            .environment(\.colorScheme, colorScheme)
        }
        .overlay {
            if pickerOpen {
                // Clicking anywhere above the composer closes the picker.
                Color.black.opacity(0.001).onTapGesture { pickerOpen = false }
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
            Composer(chat: chat, pickerOpen: $pickerOpen, large: chat.messages.isEmpty, wellHeight: wellHeight)
        }
        .animation(.snappy(duration: 0.18), value: chat.interruptedAt)
            .frame(maxWidth: columnWidth + 40)
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
            .padding(.top, 6)
    }

    /// A new chat gets a big composer, a little above the middle of the well.
    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            if case .failed(let reason) = chat.status {
                Label(reason, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.danger)
            } else {
                Greeting()
                    .padding(.bottom, 10)
            }
            composer
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background {
            if pickerOpen { Color.black.opacity(0.001).onTapGesture { pickerOpen = false } }
        }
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
        a.message.id == b.message.id && a.message.isStreaming == b.message.isStreaming && a.showActions == b.showActions
            && a.message.text.utf8.count == b.message.text.utf8.count && a.message.images.count == b.message.images.count
    }
    @ViewState private var hovered = false

    private func startEditing() {
        editCommand = leadingCommand?.command
        editText = leadingCommand?.rest ?? message.text
        editImages = message.images.compactMap(ImageImport.normalize)
        withAnimation(.snappy(duration: 0.18)) { editing = true }
        DispatchQueue.main.async { editFocused = true }
    }

    private func submitEdit() {
        let words = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = editCommand.map { "/\($0)" + (words.isEmpty ? "" : " " + words) } ?? words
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
                .font(.system(size: 15))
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
    private var leadingCommand: (command: String, rest: String)? { PiCommand.leading(message.text) }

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

    private var bubbleText: String { leadingCommand?.rest ?? message.text }

    private var userBubble: some View {
        // Not selectable: a double-click opens it for editing instead, and
        // Copy is in its menu.
        Text(bubbleText)
            .font(.system(size: 15))
            .lineSpacing(3)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                Theme.bubble,
                in: UnevenRoundedRectangle(
                    topLeadingRadius: Radius.well, bottomLeadingRadius: Radius.well,
                    bottomTrailingRadius: Radius.mark, topTrailingRadius: Radius.well,
                    style: .continuous
                )
            )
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
                            // Double-click to change what you said.
                            .onTapGesture(count: 2) { if edit != nil { startEditing() } }
                            .contextMenu {
                                if edit != nil {
                                    Button { startEditing() } label: { Label("Edit", systemImage: "pencil") }
                                }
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
            VStack(alignment: .leading, spacing: 12) {
                if message.text.isEmpty {
                    Circle()
                        .fill(Theme.live)
                        .frame(width: 8, height: 8)
                        .padding(.vertical, 6)
                        .accessibilityLabel("Waiting for the first token")
                } else {
                    // Finished blocks never change, so only the block still
                    // being written redraws as text arrives.
                    ForEach(message.markdown.blocks) { block in
                        MarkdownBlockView(block: block, isLast: message.isStreaming && block.id == message.markdown.blocks.last?.id)
                            .equatable()
                    }
                }
            }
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

private struct ProseStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: DesignValues.shared.number("chat.textSize")))
            .foregroundStyle(Theme.body)
            .lineSpacing(DesignValues.shared.number("chat.lineSpacing"))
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
                .font(.system(size: 12.5, design: .monospaced))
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

private struct Composer: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    @Binding var pickerOpen: Bool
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
    @FocusState private var focused: Bool
    /// The slash menu's highlighted row, and the word it was closed for.
    @ViewState private var slashHighlight = 0
    @ViewState private var slashDismissed: String?

    /// The word being typed, when it starts with a slash: "/asi" → "asi".
    private var slashQuery: String? {
        let text = chat.draft
        guard let last = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == " " || $0 == "\n" }).last,
              last.hasPrefix("/"), !last.dropFirst().contains("/") else { return nil }
        let query = String(last.dropFirst())
        return slashDismissed == text ? nil : query
    }

    /// Skills and commands matching what's typed after the slash. Names
    /// that start with it come first, then ones that contain it anywhere.
    private var slashMatches: [PiCommand] {
        guard let query = slashQuery?.lowercased() else { return [] }
        let chosen = Set(chat.draftCommands.map(\.name))
        let available = chat.commands.filter { !chosen.contains($0.name) }
        guard !query.isEmpty else { return available }
        let starts = available.filter { $0.title.lowercased().hasPrefix(query) || $0.name.lowercased().hasPrefix(query) }
        let contains = available.filter { command in
            !starts.contains(command)
                && (command.name.lowercased().contains(query) || command.description.lowercased().contains(query))
        }
        return starts + contains
    }

    private var slashOpen: Bool { slashQuery != nil && !slashMatches.isEmpty }

    /// Turns the slash word into a chip on the message.
    private func pickCommand(_ command: PiCommand) {
        var text = chat.draft
        if let range = text.range(of: "/" + (slashQuery ?? ""), options: .backwards) {
            text.removeSubrange(range)
        }
        chat.draft = text
        if !chat.draftCommands.contains(command) { chat.draftCommands.append(command) }
        slashHighlight = 0
        focused = true
    }

    private func slashKey(_ key: PasteMonitor.Key) -> Bool {
        guard slashOpen else { return false }
        let matches = slashMatches
        switch key {
        case .up: slashHighlight = max(0, slashHighlight - 1)
        case .down: slashHighlight = min(matches.count - 1, slashHighlight + 1)
        case .enter, .tab: pickCommand(matches[min(slashHighlight, matches.count - 1)])
        case .escape: slashDismissed = chat.draft
        }
        return true
    }

    private func focusSoon() {
        DispatchQueue.main.async {
            NSApp.keyWindow?.makeFirstResponder(nil)
            focused = true
        }
    }

    var body: some View {
        Group {
            if large {
                VStack(alignment: .leading, spacing: 4) {
                    QueuedStrip(chat: chat)
                    if !attachments.isEmpty {
                        AttachmentStrip(attachments: Bindable(chat).draftImages, warning: imageWarning)
                            .padding(.horizontal, 6)
                            .padding(.top, 6)
                    }
                    // Picked skills sit in the line, right before the words.
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if !chat.draftCommands.isEmpty {
                            CommandChips(commands: Bindable(chat).draftCommands)
                                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                        }
                        field
                            .font(.system(size: 16))
                            .lineLimit(3...12)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
                    HStack(spacing: 6) {
                        addMenu
                        Spacer(minLength: 0)
                        ModelPickerButton(chat: chat, isOpen: $pickerOpen)
                        actionButton
                    }
                }
                .padding(10)
                .background(Theme.raised, in: .rect(cornerRadius: Radius.control + 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control + 10, style: .continuous)
                        .strokeBorder(Theme.ink.opacity(focused ? 0.10 : 0.05))
                )
            } else {
                // The box holds what you write; the model sits just below it,
                // out of the way of the text.
                VStack(alignment: .trailing, spacing: 2) {
                VStack(alignment: .leading, spacing: 6) {
                    QueuedStrip(chat: chat)
                    if !attachments.isEmpty {
                        AttachmentStrip(attachments: Bindable(chat).draftImages, warning: imageWarning)
                            .padding(.horizontal, 4)
                            .padding(.top, 4)
                    }
                    HStack(alignment: .bottom, spacing: 6) {
                        addMenu
                        if !chat.draftCommands.isEmpty {
                            CommandChips(commands: Bindable(chat).draftCommands)
                                .padding(.vertical, 3)
                        }
                        field
                            .font(.system(size: 15))
                            .lineLimit(1...10)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        actionButton
                    }
                }
                .padding(6)
                .background(Theme.raised, in: .rect(cornerRadius: Radius.composer, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.composer, style: .continuous)
                        .strokeBorder(Theme.ink.opacity(focused ? 0.10 : 0.0))
                )
                .animation(.easeOut(duration: 0.15), value: focused)
                ModelPickerButton(chat: chat, isOpen: $pickerOpen)
                    .padding(.trailing, 4)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { composerHeight = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("well")) } action: { frameInWell = $0 }
        .overlay(alignment: opensUpward ? .bottomTrailing : .topTrailing) {
            if pickerOpen {
                ModelPanel(
                    models: chat.availableModels,
                    current: chat.model,
                    thinkingLevels: chat.thinkingLevels,
                    thinkingLevel: chat.thinkingLevel,
                    pickModel: { option in
                        chat.setModel(option)
                        // New chats start on the model picked last.
                        model.preferences.agent.defaultModel = option.id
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
                    options: AnyView(ChatOptions(chat: chat)),
                    maxHeight: roomForPanel,
                    favourites: model.preferences.favouriteModels,
                    recents: model.preferences.recentModels,
                    toggleFavourite: { model.preferences.toggleFavourite($0.id) },
                    close: { pickerOpen = false }
                )
                    // 8 pt clear of the composer, right edges aligned.
                    .offset(x: large ? -48 : -38, y: opensUpward ? -(composerHeight + 6) : composerHeight + 6)
                    .transition(.scale(scale: 0.97, anchor: opensUpward ? .bottomTrailing : .topTrailing).combined(with: .opacity))
            }
        }
        .overlay(alignment: opensUpward ? .bottomLeading : .topLeading) {
            if slashOpen {
                SlashMenu(commands: slashMatches, highlighted: min(slashHighlight, slashMatches.count - 1),
                          maxHeight: min(320, roomForPanel)) { pickCommand($0) }
                    .offset(y: opensUpward ? -(composerHeight + 6) : composerHeight + 6)
                    .transition(.opacity)
            }
        }
        .onChange(of: slashQuery) { _, _ in slashHighlight = 0 }
        .animation(.snappy(duration: 0.12), value: slashOpen)
        .animation(.snappy(duration: 0.16), value: pickerOpen)
        .animation(.snappy(duration: 0.18), value: attachments.count)
        .onAppear {
            focused = true
            paste.install { add($0) }
            paste.onCommandReturn = { send(.steer) }
            paste.onKey = { slashKey($0) }
            if !model.pendingAttachments.isEmpty {
                attachments += model.pendingAttachments
                model.pendingAttachments = []
            }
        }
        .onDisappear { paste.remove() }
        .onChange(of: focused) { _, isFocused in paste.isFocused = isFocused }
        // Opening or switching to a chat puts the cursor in the box, ready
        // to type. Deferred a tick so it wins over the sidebar click.
        .onChange(of: chat.id) { _, _ in focusSoon() }
        .onChange(of: large) { _, _ in focusSoon() }
        .task { focusSoon() }
        .onChange(of: pickerOpen) { _, open in if !open { focused = true } }
    }

    private func add(_ images: [ImageAttachment]) {
        attachments.append(contentsOf: images)
        focused = true
    }

    /// Shown when the chosen model can't look at images.
    private var imageWarning: String? {
        guard let current = chat.model, !current.input.contains("image") else { return nil }
        return "\(ModelPanel.shortName(current)) can't read images. Pick a model marked Images."
    }

    private var canSend: Bool {
        !trimmedDraft.isEmpty || !chat.draftCommands.isEmpty || (!attachments.isEmpty && imageWarning == nil)
    }

    private var field: some View {
        TextField(placeholder, text: Bindable(chat).draft, axis: .vertical)
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit { send(.queue) }
    }

    private var addMenu: some View {
        Menu {
            Group {
                Button { add(ImageImport.choose()) } label: { Label("Attach Images…", systemImage: "photo.on.rectangle") }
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
        return chat.messages.isEmpty ? "Message" : "Reply"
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
        // A picked skill or command leads the message, which is how Pi runs
        // it ("/skill:name the request"). Pi runs one per message; any others
        // are named so the agent loads them too.
        var text = trimmedDraft
        if let first = chat.draftCommands.first {
            text = "/\(first.name)" + (text.isEmpty ? "" : " " + text)
            let others = chat.draftCommands.dropFirst().map(\.title)
            if !others.isEmpty { text += "\n\nAlso use: " + others.joined(separator: ", ") + "." }
        }
        // Images go only to models that can read them.
        chat.send(text, images: imageWarning == nil ? attachments : [], mode: mode)
        draft = ""
        attachments = []
        chat.draftCommands = []
    }
}

/// Per-chat agent settings Pi supports, shown under the thinking control.
private struct ChatOptions: View {
    @Bindable var chat: ChatSession

    var body: some View {
        VStack(spacing: 2) {
            row("Compact long chats", "rectangle.compress.vertical") {
                Toggle("", isOn: Binding(get: { chat.autoCompaction }, set: { chat.setAutoCompaction($0) }))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
            row("Retry when the provider is busy", "arrow.clockwise") {
                Toggle("", isOn: Binding(get: { chat.autoRetry }, set: { chat.setAutoRetry($0) }))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
        }
    }

    private func row<Control: View>(_ title: String, _ icon: String, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.tertiary)
                .frame(width: 16)
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 8)
            control()
        }
        .frame(height: 32)
    }
}

/// A short, friendly line above the new-chat composer. It changes every
/// few seconds with a soft cross-fade, starting on a random line.
private struct Greeting: View {
    static let lines = [
        "What are we making today?",
        "Bring me a messy idea.",
        "Start rough. We'll sand it down.",
        "Got a hunch? Let's chase it.",
        "Half a thought is plenty.",
        "Paste the tangle, I'll find the thread.",
        "Where should we start?",
        "Tiny question or big plan, both welcome.",
    ]

    @ViewState private var index = Int.random(in: 0..<Greeting.lines.count)

    var body: some View {
        Text(Self.lines[index])
            .font(.system(size: 30, weight: .semibold))
            .tracking(-0.4)
            .foregroundStyle(Theme.text)
            .id(index)
            .transition(.opacity.combined(with: .offset(y: 4)))
            .frame(height: 40)
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(7))
                    withAnimation(.easeInOut(duration: 0.45)) {
                        index = (index + 1) % Self.lines.count
                    }
                }
            }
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

/// One markdown block. Equatable, so SwiftUI skips it when it hasn't changed.
private struct MarkdownBlockView: View, Equatable {
    let block: MarkdownBlock
    /// The block being written gets a live caret.
    let isLast: Bool

    var body: some View {
        switch block.kind {
        case .paragraph:
            prose(block.inline)
        case .heading(let level):
            Text(block.inline)
                .font(.system(size: [22, 19, 17, 15.5, 15, 15][min(level, 6) - 1], weight: .semibold))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
                .padding(.top, level <= 2 ? 6 : 2)
        case .bullet(let indent):
            item(marker: "•", indent: indent)
        case .ordered(let indent, let number):
            item(marker: number + ".", indent: indent)
        case .quote:
            HStack(alignment: .top, spacing: 12) {
                Capsule().fill(Theme.ink.opacity(0.15)).frame(width: 3)
                prose(block.inline).foregroundStyle(Theme.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        case .code(let language):
            CodeBlock(language: language, code: block.source)
        case .table:
            table
        case .rule:
            Rectangle().fill(Theme.hairline).frame(height: 1).padding(.vertical, 6)
        }
    }

    private func prose(_ text: AttributedString) -> some View {
        Group {
            if isLast {
                Text("\(Text(text))\(Text(" ▍").foregroundStyle(Theme.live))")
            } else {
                Text(text)
            }
        }
        .modifier(ProseStyle())
    }

    private func item(marker: String, indent: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(marker)
                .font(.system(size: DesignValues.shared.number("chat.textSize")))
                .foregroundStyle(Theme.tertiary)
                .frame(minWidth: 14, alignment: .trailing)
            prose(block.inline)
        }
        .padding(.leading, CGFloat(indent) * 20)
    }

    private var table: some View {
        let rows = block.rows
        return Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, cells in
                GridRow {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                        Text(cell)
                            .font(.system(size: 13.5, weight: index == 0 ? .semibold : .regular))
                            .foregroundStyle(index == 0 ? Theme.text : Theme.body)
                    }
                }
                if index == 0 { Divider().gridCellUnsizedAxes(.horizontal) }
            }
        }
        .textSelection(.enabled)
        .padding(12)
        .background(Theme.ink.opacity(0.03), in: .rect(cornerRadius: Radius.control, style: .continuous))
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

/// What the slash word can turn into: this chat's skills, prompt templates
/// and extension commands, narrowed as you type.
private struct SlashMenu: View {
    let commands: [PiCommand]
    let highlighted: Int
    let maxHeight: CGFloat
    let pick: (PiCommand) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(commands.enumerated()), id: \.element.id) { index, command in
                        SlashRow(command: command, isHighlighted: index == highlighted) { pick(command) }
                            .id(command.id)
                    }
                }
                .padding(5)
            }
            .scrollIndicators(.never)
            .onChange(of: highlighted) { _, index in
                guard commands.indices.contains(index) else { return }
                proxy.scrollTo(commands[index].id)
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
    let command: PiCommand
    let isHighlighted: Bool
    let pick: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: pick) {
            HStack(spacing: 10) {
                Image(systemName: CommandChips.icon(command.source))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isHighlighted || hovered ? Theme.text : Theme.secondary)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(command.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    if !command.description.isEmpty {
                        Text(command.description)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Text(CommandChips.kind(command.source))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 10)
            .frame(height: command.description.isEmpty ? 32 : 42)
            .background(isHighlighted || hovered ? Theme.hover : .clear,
                        in: .rect(cornerRadius: Radius.row, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

/// The skills and commands picked for the next message, each removable.
private struct CommandChips: View {
    @Binding var commands: [PiCommand]

    static func icon(_ source: PiCommand.Source) -> String {
        switch source {
        case .skill: "book.closed"
        case .prompt: "text.quote"
        case .`extension`: "puzzlepiece.extension"
        }
    }

    static func kind(_ source: PiCommand.Source) -> String {
        switch source {
        case .skill: "Skill"
        case .prompt: "Template"
        case .`extension`: "Command"
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(commands) { command in
                HStack(spacing: 6) {
                    Image(systemName: Self.icon(command.source))
                        .font(.system(size: 11, weight: .medium))
                    Text(command.title)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                    Button {
                        withAnimation(.snappy(duration: 0.15)) { commands.removeAll { $0 == command } }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(Theme.tertiary)
                            .frame(width: 16, height: 16)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .hoverHighlight(radius: Radius.mark)
                    .accessibilityLabel("Remove \(command.title)")
                }
                .foregroundStyle(Theme.text)
                .padding(.leading, 8)
                .padding(.trailing, 3)
                .frame(height: 26)
                .background(Theme.ink.opacity(0.07), in: .rect(cornerRadius: Radius.row, style: .continuous))
                .help(command.description)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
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
