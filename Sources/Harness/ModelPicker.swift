import PiKit
import SwiftUI

/// The model control in the composer: a provider badge and short name that
/// opens a searchable list grouped by provider, with thinking level below.
struct ModelPicker: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    @ViewState private var isOpen = false
    @ViewState private var hovered = false

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            HStack(spacing: 6) {
                if let current = chat.model {
                    ProviderBadge(provider: current.provider)
                    Text(Self.shortName(current))
                } else {
                    Text("Model")
                }
                if chat.thinkingLevels.count > 1, chat.thinkingLevel != "off", !chat.thinkingLevel.isEmpty {
                    Image(systemName: "brain")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.secondary)
                        .help("Thinking: \(chat.thinkingLevel)")
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(Theme.secondary)
            }
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.nav)
            .padding(.leading, chat.model == nil ? 10 : 6)
            .padding(.trailing, 10)
            .frame(height: 28)
            .background(hovered || isOpen ? Color(hex: 0x3B3A37) : Theme.chip, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovered = $0 }
        .accessibilityLabel("Model: \(chat.model?.name ?? "none")")
        .popover(isPresented: $isOpen, arrowEdge: .top) {
            ModelList(chat: chat) { picked in
                chat.setModel(picked)
                // New chats start on the model picked last.
                model.preferences.agent.defaultModel = picked.id
                isOpen = false
            }
        }
    }

    static func shortName(_ model: PiModel) -> String {
        model.name.hasPrefix("Claude ") ? String(model.name.dropFirst("Claude ".count)) : model.name
    }
}

private struct ModelList: View {
    let chat: ChatSession
    let pick: (PiModel) -> Void
    @ViewState private var query = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                TextField("Search models", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .focused($searchFocused)
                    .onSubmit { if let first = filtered.first { pick(first) } }
            }
            .padding(.horizontal, 14)
            .frame(height: 44)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(providers, id: \.self) { provider in
                        Text(ProviderBadge.displayName(provider))
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.leading, 10)
                            .padding(.top, 10)
                            .padding(.bottom, 4)
                        ForEach(filtered.filter { $0.provider == provider }) { option in
                            ModelRow(option: option, isCurrent: option == chat.model) { pick(option) }
                        }
                    }
                    if filtered.isEmpty {
                        Text(chat.availableModels.isEmpty ? "Loading models…" : "No models match “\(query)”")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondary)
                            .padding(14)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 6)
            }
            .frame(height: min(CGFloat(filtered.count) * 41 + CGFloat(providers.count) * 30 + 16, 380))

            if chat.thinkingLevels.count > 1 {
                thinkingRow
            }
        }
        .frame(width: 330)
        .background(Theme.popover)
        .onAppear { searchFocused = true }
    }

    private var thinkingRow: some View {
        HStack(spacing: 4) {
            Image(systemName: "brain")
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .frame(width: 18)
            Text("Thinking")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 8)
            ForEach(chat.thinkingLevels, id: \.self) { level in
                Button {
                    chat.setThinkingLevel(level)
                } label: {
                    Text(level.capitalized)
                        .font(.system(size: 12))
                        .foregroundStyle(level == chat.thinkingLevel ? Theme.text : Theme.secondary)
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(level == chat.thinkingLevel ? Color.white.opacity(0.12) : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(level == chat.thinkingLevel ? .isSelected : [])
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Color.white.opacity(0.03))
    }

    private var filtered: [PiModel] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return chat.availableModels }
        return chat.availableModels.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.modelID.localizedCaseInsensitiveContains(q)
                || ProviderBadge.displayName($0.provider).localizedCaseInsensitiveContains(q)
        }
    }

    private var providers: [String] {
        var seen: [String] = []
        for option in filtered where !seen.contains(option.provider) { seen.append(option.provider) }
        return seen
    }
}

private struct ModelRow: View {
    let option: PiModel
    let isCurrent: Bool
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ProviderBadge(provider: option.provider, size: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(option.name)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.text)
                    Text(option.modelID)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.tertiary)
                }
                Spacer(minLength: 0)
                if option.reasoning {
                    Image(systemName: "brain")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.tertiary)
                        .help("Supports thinking")
                }
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.text)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(hovered ? Color.white.opacity(0.07) : isCurrent ? Theme.hover : .clear, in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
