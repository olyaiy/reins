import PiKit
import SwiftUI

private let columnWidth: CGFloat = 740

struct ChatWell: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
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
            .scrollIndicators(.automatic)
            .overlay {
                if case .failed(let reason) = chat.status {
                    ContentUnavailableView(
                        "The agent isn't running",
                        systemImage: "exclamationmark.triangle",
                        description: Text(reason)
                    )
                }
            }

            Composer(chat: chat)
                .frame(maxWidth: columnWidth + 40)
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
                .padding(.top, 6)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(chat.title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
            if let ttft = chat.timeToFirstToken {
                Text("first token \(Self.milliseconds(ttft)) ms")
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(Theme.tertiary)
            }
            Spacer(minLength: 0)
            IconButton(
                systemImage: model.panelOpen ? "sidebar.right" : "globe",
                label: model.panelOpen ? "Hide browser (⌘\\)" : "Open browser (⌘\\)"
            ) {
                model.togglePanel()
            }
        }
        // Leave room for the traffic lights when the sidebar is hidden.
        .padding(.leading, model.sidebarVisible ? 26 : 84)
        .padding(.trailing, 12)
        .frame(height: 50)
    }

    private static func milliseconds(_ duration: Duration) -> Int64 {
        duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000
    }
}

private struct MessageRow: View {
    let message: ChatMessage

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .font(.system(size: 15))
                .lineSpacing(3)
                .textSelection(.enabled)
                .padding(.horizontal, 15)
                .padding(.vertical, 10)
                .background(
                    Theme.bubble,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 18, bottomLeadingRadius: 18,
                        bottomTrailingRadius: 6, topTrailingRadius: 18,
                        style: .continuous
                    )
                )
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 90)

        case .assistant:
            Group {
                if message.text.isEmpty {
                    Circle()
                        .fill(Theme.live)
                        .frame(width: 8, height: 8)
                        .padding(.vertical, 6)
                        .accessibilityLabel("Waiting for the first token")
                } else if let rendered = message.rendered {
                    Text(rendered)
                } else {
                    // Plain text while streaming: no markdown parse per token.
                    Text("\(Text(message.text))\(Text(" ▍").foregroundStyle(Theme.live))")
                }
            }
            .font(.system(size: 15))
            .foregroundStyle(Theme.body)
            .lineSpacing(4)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)

        case .error:
            Label(message.text, systemImage: "exclamationmark.triangle")
                .font(.system(size: 13))
                .foregroundStyle(Theme.danger)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct Composer: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    @ViewState private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            Menu {
                Button("Open Browser") { if !model.panelOpen { model.togglePanel() } }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(.circle)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Add")

            TextField(placeholder, text: $draft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .lineLimit(1...10)
                .focused($focused)
                .onSubmit(send)
                .padding(.vertical, 7)
                .padding(.horizontal, 2)

            ModelPicker(chat: chat)
                .padding(.bottom, 2)

            actionButton
        }
        .padding(6)
        .background(Theme.raised, in: .rect(cornerRadius: 22, style: .continuous))
        .onAppear { focused = true }
    }

    private var placeholder: String {
        if chat.isRunning { return "Steer the run" }
        return chat.messages.isEmpty ? "Message \(chat.model.map(ModelPicker.shortName) ?? "the agent")" : "Reply"
    }

    @ViewBuilder private var actionButton: some View {
        if chat.isRunning && trimmedDraft.isEmpty {
            Button(action: chat.stop) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Theme.window)
                    .frame(width: 11, height: 11)
                    .frame(width: 32, height: 32)
                    .background(Theme.text, in: .circle)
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
                    .background(trimmedDraft.isEmpty ? Theme.chip : Theme.text, in: .circle)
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
