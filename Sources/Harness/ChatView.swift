import AppKit
import PiKit
import SwiftUI

private let columnWidth: CGFloat = 740

struct ChatWell: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    @ViewState private var pickerOpen = false

    var body: some View {
        VStack(spacing: 0) {
            WellHeader(title: chat.title) {
                if let ttft = chat.timeToFirstToken {
                    Text("first token \(Self.milliseconds(ttft)) ms")
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(Theme.tertiary)
                }
            } trailing: {
                IconButton(
                    systemImage: "sidebar.right",
                    label: model.panelOpen ? "Hide browser (⌘\\)" : "Show browser (⌘\\)"
                ) { model.togglePanel() }
            }

            if chat.messages.isEmpty {
                emptyState
            } else {
                transcript
                composer
            }
        }
    }

    private var transcript: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                ForEach(chat.messages) { message in
                    MessageRow(message: message)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
            .frame(maxWidth: columnWidth)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.bottom)
        .overlay {
            if pickerOpen {
                // Clicking anywhere above the composer closes the picker.
                Color.black.opacity(0.001).onTapGesture { pickerOpen = false }
            }
        }
    }

    private var composer: some View {
        Composer(chat: chat, pickerOpen: $pickerOpen, large: chat.messages.isEmpty)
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

private struct MessageRow: View {
    let message: ChatMessage
    @ViewState private var hovered = false

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .font(.system(size: 15))
                .lineSpacing(3)
                .textSelection(.enabled)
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
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 90)

        case .assistant:
            VStack(alignment: .leading, spacing: 12) {
                if message.text.isEmpty {
                    Circle()
                        .fill(Theme.live)
                        .frame(width: 8, height: 8)
                        .padding(.vertical, 6)
                        .accessibilityLabel("Waiting for the first token")
                } else if message.blocks.isEmpty {
                    // Plain text while streaming: no parsing per token.
                    Text("\(Text(message.text))\(Text(" ▍").foregroundStyle(Theme.live))")
                        .modifier(ProseStyle())
                } else {
                    ForEach(Array(message.blocks.enumerated()), id: \.offset) { _, block in
                        switch block {
                        case .text(let text):
                            Text(text).modifier(ProseStyle())
                        case .code(let language, let code):
                            CodeBlock(language: language, code: code)
                        }
                    }
                    HStack(spacing: 2) {
                        IconButton(systemImage: "doc.on.doc", label: "Copy reply", size: 26) {
                            copyToPasteboard(message.text)
                        }
                    }
                    .opacity(hovered ? 1 : 0)
                    .padding(.top, -4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onHover { hovered = $0 }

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
            .font(.system(size: 15))
            .foregroundStyle(Theme.body)
            .lineSpacing(4)
            .textSelection(.enabled)
            .tint(Theme.text)
    }
}

private struct CodeBlock: View {
    let language: String
    let code: String
    @ViewState private var copied = false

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
                        .foregroundStyle(Theme.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)

            ScrollView(.horizontal) {
                Text(code)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(Theme.body)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
            }
            .scrollIndicators(.never)
        }
        .background(Color(hex: 0x161615), in: .rect(cornerRadius: Radius.control, style: .continuous))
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
    private var opensUpward: Bool { !large }
    @ViewState private var draft = ""
    @ViewState private var composerHeight: CGFloat = 44
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if large {
                VStack(alignment: .leading, spacing: 4) {
                    field
                        .font(.system(size: 16))
                        .lineLimit(3...12)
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
                        .strokeBorder(Color.white.opacity(focused ? 0.10 : 0.05))
                )
            } else {
                HStack(alignment: .bottom, spacing: 6) {
                    addMenu
                    field
                        .font(.system(size: 15))
                        .lineLimit(1...10)
                        .padding(.vertical, 7)
                    ModelPickerButton(chat: chat, isOpen: $pickerOpen)
                    actionButton
                }
                .padding(6)
                .background(Theme.raised, in: .rect(cornerRadius: Radius.composer, style: .continuous))
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { composerHeight = $0 }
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
                    },
                    pickThinking: { level in
                        chat.setThinkingLevel(level)
                        model.preferences.agent.thinking = level
                    },
                    connect: { _ in model.route = .settings },
                    close: { pickerOpen = false }
                )
                    // 8 pt clear of the composer, right edges aligned.
                    .offset(x: large ? -48 : -38, y: opensUpward ? -(composerHeight + 6) : composerHeight + 6)
                    .transition(.scale(scale: 0.97, anchor: opensUpward ? .bottomTrailing : .topTrailing).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.16), value: pickerOpen)
        .onAppear { focused = true }
        .onChange(of: pickerOpen) { _, open in if !open { focused = true } }
    }

    private var field: some View {
        TextField(placeholder, text: $draft, axis: .vertical)
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit(send)
    }

    private var addMenu: some View {
        Menu {
            Button("Show Browser") { if !model.panelOpen { model.togglePanel() } }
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
        .fixedSize()
        .accessibilityLabel("Add")
    }

    private var placeholder: String {
        if chat.isRunning { return "Steer the run" }
        // The model is named on the button beside the field, so keep this short.
        return chat.messages.isEmpty ? "Message" : "Reply"
    }

    @ViewBuilder private var actionButton: some View {
        if chat.isRunning && trimmedDraft.isEmpty {
            Button(action: chat.stop) {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(Theme.window)
                    .frame(width: 11, height: 11)
                    .frame(width: 32, height: 32)
                    .background(Theme.text, in: .rect(cornerRadius: Radius.control, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Stop (⌘.)")
            .keyboardShortcut(".", modifiers: .command)
            .accessibilityLabel("Stop")
        } else {
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(trimmedDraft.isEmpty ? Theme.tertiary : Theme.window)
                    .frame(width: 32, height: 32)
                    .background(
                        trimmedDraft.isEmpty ? Theme.control : Theme.text,
                        in: .rect(cornerRadius: Radius.control, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(trimmedDraft.isEmpty)
            .help(chat.isRunning ? "Steer" : "Send")
            .accessibilityLabel(chat.isRunning ? "Steer" : "Send")
        }
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func send() {
        guard !trimmedDraft.isEmpty else { return }
        chat.send(draft)
        draft = ""
    }
}
