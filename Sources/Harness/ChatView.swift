import PiKit
import SwiftUI

private let columnWidth: CGFloat = 780

struct ChatView: View {
    let chat: ChatSession

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                ForEach(chat.messages) { message in
                    MessageRow(message: message)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: columnWidth)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.bottom)
        .overlay {
            if chat.messages.isEmpty { EmptyState(chat: chat) }
        }
        // The composer floats as glass; the transcript scrolls underneath it.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Composer(chat: chat)
        }
        .navigationTitle(chat.title)
        .navigationSubtitle(subtitle)
    }

    private var subtitle: String {
        guard let duration = chat.timeToFirstToken else { return "" }
        let ms = duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000
        return "First token in \(ms) ms"
    }
}

private struct EmptyState: View {
    let chat: ChatSession

    var body: some View {
        if case .failed(let reason) = chat.status {
            ContentUnavailableView("Agent Not Running", systemImage: "exclamationmark.triangle", description: Text(reason))
        } else {
            Text("What can I help with?")
                .font(.title)
                .fontWeight(.medium)
                .foregroundStyle(.tertiary)
        }
    }
}

private struct MessageRow: View {
    let message: ChatMessage

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.quaternary.opacity(0.7), in: .rect(cornerRadius: 18))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 60)

        case .assistant:
            Group {
                if message.text.isEmpty {
                    ProgressView()
                        .controlSize(.small)
                } else if let rendered = message.rendered {
                    Text(rendered)
                } else {
                    // Plain text while streaming: no markdown parse per token.
                    Text(message.text)
                }
            }
            .textSelection(.enabled)
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)

        case .error:
            Label(message.text, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.red)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct Composer: View {
    let chat: ChatSession
    @ViewState private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Message", text: $draft, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...10)
                .font(.body)
                .focused($focused)
                .onSubmit(send)

            HStack(spacing: 16) {
                ModelMenu(chat: chat)
                ThinkingMenu(chat: chat)
                Spacer(minLength: 0)
                actionButton
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .padding(.top, 13)
        .padding(.bottom, 9)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .frame(maxWidth: columnWidth)
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .padding(.top, 6)
        .onAppear { focused = true }
    }

    @ViewBuilder private var actionButton: some View {
        if chat.isRunning && trimmedDraft.isEmpty {
            Button(action: chat.stop) {
                Image(systemName: "stop.fill")
                    .frame(width: 28, height: 28)
                    .background(.primary.opacity(0.12), in: .circle)
            }
            .buttonStyle(.plain)
            .help("Stop")
            .keyboardShortcut(".", modifiers: .command)
        } else {
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .fontWeight(.semibold)
                    .foregroundStyle(trimmedDraft.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.background))
                    .frame(width: 28, height: 28)
                    .background(trimmedDraft.isEmpty ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.primary), in: .circle)
            }
            .buttonStyle(.plain)
            .disabled(trimmedDraft.isEmpty)
            .help(chat.isRunning ? "Steer" : "Send")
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

private struct ModelMenu: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession

    var body: some View {
        Menu {
            ForEach(providers, id: \.self) { provider in
                Section(provider.capitalized) {
                    ForEach(chat.availableModels.filter { $0.provider == provider }) { option in
                        Button {
                            chat.setModel(option)
                            // New chats start on the model picked last.
                            model.preferences.agent.defaultModel = option.id
                        } label: {
                            if option == chat.model {
                                Label(option.name, systemImage: "checkmark")
                            } else {
                                Text(option.name)
                            }
                        }
                    }
                }
            }
        } label: {
            MenuLabel(text: chat.model?.name ?? "Model")
        }
        .composerMenuStyle()
        .help("Model")
    }

    private var providers: [String] {
        Array(Set(chat.availableModels.map(\.provider))).sorted()
    }
}

private struct ThinkingMenu: View {
    let chat: ChatSession

    var body: some View {
        // A model without reasoning support reports only "off".
        if chat.thinkingLevels.count > 1 {
            Menu {
                ForEach(chat.thinkingLevels, id: \.self) { level in
                    Button {
                        chat.setThinkingLevel(level)
                    } label: {
                        if level == chat.thinkingLevel {
                            Label(level.capitalized, systemImage: "checkmark")
                        } else {
                            Text(level.capitalized)
                        }
                    }
                }
            } label: {
                MenuLabel(text: "Thinking: \(chat.thinkingLevel.capitalized)")
            }
            .composerMenuStyle()
            .help("Thinking level")
        }
    }
}

private struct MenuLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Text(text)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .contentShape(.rect)
    }
}

private extension View {
    func composerMenuStyle() -> some View {
        menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
    }
}
