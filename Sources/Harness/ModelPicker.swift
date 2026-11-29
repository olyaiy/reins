import PiKit
import SwiftUI

/// The model control in the composer: provider mark, short name, chevron.
struct ModelPickerButton: View {
    let chat: ChatSession
    @Binding var isOpen: Bool
    @ViewState private var hovered = false

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            HStack(spacing: 7) {
                if let current = chat.model {
                    ProviderBadge(provider: current.provider, size: 16)
                    Text(ModelPanel.shortName(current))
                } else {
                    ProgressView().controlSize(.mini)
                    Text("Loading")
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.tertiary)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Theme.nav)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(height: 32)
            .background(
                hovered || isOpen ? Theme.controlHover : Theme.control,
                in: .rect(cornerRadius: Radius.control, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovered = $0 }
        .help("Choose model")
        .accessibilityLabel("Model: \(chat.model?.name ?? "loading")")
    }
}

/// A searchable, keyboard-driven list of models grouped by provider, with
/// the thinking level underneath. Floats above the composer.
struct ModelPanel: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    let close: () -> Void
    @ViewState private var query = ""
    @ViewState private var highlighted: String?
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchRow
            Theme.hairline.frame(height: 1)
            list
            if chat.thinkingLevels.count > 1 {
                Theme.hairline.frame(height: 1)
                thinkingRow
            }
        }
        .frame(width: 360)
        .background(Theme.panel, in: .rect(cornerRadius: Radius.well, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.well, style: .continuous)
                .strokeBorder(Color.white.opacity(0.07))
        )
        .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
        .onAppear {
            highlighted = chat.model?.id ?? filtered.first?.id
            searchFocused = true
        }
    }

    private var searchRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.tertiary)
            TextField("Search models", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .focused($searchFocused)
                .onSubmit { if let option = highlightedModel { pick(option) } }
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) { close(); return .handled }
                .onChange(of: query) { _, _ in highlighted = filtered.first?.id }
            Text("esc")
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiary)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(providers, id: \.self) { provider in
                        Text(ProviderBadge.displayName(provider))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.leading, 8)
                            .padding(.top, 10)
                            .padding(.bottom, 4)
                        ForEach(filtered.filter { $0.provider == provider }) { option in
                            ModelRow(
                                option: option,
                                isCurrent: option == chat.model,
                                isHighlighted: option.id == highlighted,
                                showsThinking: !filtered.allSatisfy(\.reasoning),
                                hover: { highlighted = option.id },
                                action: { pick(option) }
                            )
                            .id(option.id)
                        }
                    }
                    if filtered.isEmpty {
                        Text(chat.availableModels.isEmpty ? "Loading models…" : "No models match “\(query)”")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 14)
                    }
                }
                .padding(6)
            }
            .scrollIndicators(.never)
            .frame(height: min(CGFloat(filtered.count) * 35 + CGFloat(providers.count) * 29 + 14, 340))
            .onChange(of: highlighted) { _, id in
                if let id { withAnimation(.linear(duration: 0.08)) { proxy.scrollTo(id) } }
            }
            .onAppear { if let id = highlighted { proxy.scrollTo(id, anchor: .center) } }
        }
    }

    private var thinkingRow: some View {
        HStack(spacing: 10) {
            Text("Thinking")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                ForEach(chat.thinkingLevels, id: \.self) { level in
                    let isOn = level == chat.thinkingLevel
                    Button {
                        chat.setThinkingLevel(level)
                    } label: {
                        Text(level.capitalized)
                            .font(.system(size: 12, weight: isOn ? .medium : .regular))
                            .foregroundStyle(isOn ? Theme.text : Theme.secondary)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(isOn ? Theme.controlHover : .clear, in: .rect(cornerRadius: 6, style: .continuous))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(2)
            .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
    }

    // MARK: Data

    private var filtered: [PiModel] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return chat.availableModels }
        return chat.availableModels.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.modelID.localizedCaseInsensitiveContains(q)
                || ProviderBadge.displayName($0.provider).localizedCaseInsensitiveContains(q)
        }
    }

    /// Providers in the order their models are listed, which is also the
    /// order the keyboard walks through them.
    private var providers: [String] {
        var seen: [String] = []
        for option in filtered where !seen.contains(option.provider) { seen.append(option.provider) }
        return seen
    }

    private var ordered: [PiModel] {
        providers.flatMap { provider in filtered.filter { $0.provider == provider } }
    }

    private var highlightedModel: PiModel? {
        ordered.first { $0.id == highlighted } ?? ordered.first
    }

    private func move(_ step: Int) {
        let list = ordered
        guard !list.isEmpty else { return }
        let index = list.firstIndex { $0.id == highlighted } ?? -step
        highlighted = list[min(max(index + step, 0), list.count - 1)].id
    }

    private func pick(_ option: PiModel) {
        chat.setModel(option)
        // New chats start on the model picked last.
        model.preferences.agent.defaultModel = option.id
        close()
    }

    static func shortName(_ model: PiModel) -> String {
        model.name.hasPrefix("Claude ") ? String(model.name.dropFirst("Claude ".count)) : model.name
    }
}

private struct ModelRow: View {
    let option: PiModel
    let isCurrent: Bool
    let isHighlighted: Bool
    /// Marking thinking only helps when some listed models can't think.
    let showsThinking: Bool
    let hover: () -> Void
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ProviderBadge(provider: option.provider, size: 18)
                Text(option.name)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if showsThinking && option.reasoning {
                    Image(systemName: "brain")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.tertiary)
                        .help("Supports thinking")
                }
                if let window = option.contextWindow {
                    Text(Self.tokens(window))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(Theme.tertiary)
                        .frame(minWidth: 34, alignment: .trailing)
                        .help("Context window: \(window.formatted()) tokens")
                }
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .opacity(isCurrent ? 1 : 0)
                    .frame(width: 14)
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            .background(isHighlighted ? Theme.selected : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { if $0 { hover() } }
        .help(option.modelID)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    static func tokens(_ count: Int) -> String {
        count >= 1_000_000 ? "\(count / 1_000_000)M" : "\(count / 1000)K"
    }
}
