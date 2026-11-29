import PiKit
import SwiftUI

// MARK: - Catalog

/// Turns Pi's flat model list into what a person wants to choose from:
/// the newest model of each family first, everything else one step away.
struct ModelCatalog {
    struct Entry: Identifiable, Equatable {
        let model: PiModel
        /// Name without the "Claude " prefix or a "(latest)" suffix.
        let title: String
        let family: String
        let summary: String?
        var id: String { model.id }
    }

    let latest: [Entry]
    let older: [Entry]

    init(models: [PiModel], current: PiModel?) {
        // Pi lists both "Sonnet 4.5 (latest)" and the dated "Sonnet 4.5".
        // Keep the alias, which tracks the newest snapshot, and drop the rest.
        let aliased = Set(models.filter { $0.name.hasSuffix(" (latest)") }.map { Self.clean($0.name) })
        let entries = models.compactMap { model -> Entry? in
            let title = Self.clean(model.name)
            if aliased.contains(title), !model.name.hasSuffix(" (latest)"), model != current { return nil }
            let family = Self.family(of: title, provider: model.provider)
            return Entry(model: model, title: Self.short(title), family: family, summary: Self.summary(for: family))
        }

        var newest: [String: Entry] = [:]
        for entry in entries {
            if let best = newest[entry.family], Self.version(best.title) >= Self.version(entry.title) { continue }
            newest[entry.family] = entry
        }
        var latest = newest.values.sorted(by: Self.order)
        var older = entries.filter { newest[$0.family] != $0 }
            .sorted { ($0.model.provider, $0.family, Self.version($1.title)) < ($1.model.provider, $1.family, Self.version($0.title)) }
        // The model in use is always one glance away.
        if let current, let index = older.firstIndex(where: { $0.model == current }) {
            latest.insert(older.remove(at: index), at: 0)
        }
        self.latest = latest
        self.older = older
    }

    // MARK: Naming

    static func clean(_ name: String) -> String {
        name.hasSuffix(" (latest)") ? String(name.dropLast(" (latest)".count)) : name
    }

    static func short(_ name: String) -> String {
        name.hasPrefix("Claude ") ? String(name.dropFirst("Claude ".count)) : name
    }

    /// "Claude Opus 5.5" → "Claude Opus"; "DeepSeek V4.1 Flash" → "DeepSeek Flash".
    static func family(of name: String, provider: String) -> String {
        let words = name.split(separator: " ").filter { !$0.contains(where: \.isNumber) }
        return words.isEmpty ? provider : words.joined(separator: " ")
    }

    /// Numbers in the name, compared in order: "5.5" beats "5", "4.6" beats "4.5".
    static func version(_ name: String) -> [Int] {
        name.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    }

    static func summary(for family: String) -> String? {
        switch family {
        case "Claude Fable": "Most intelligent"
        case "Claude Opus": "Deep reasoning and long tasks"
        case "Claude Sonnet": "Fast and capable"
        case "Claude Haiku": "Quickest replies"
        default: nil
        }
    }

    private static let familyRank = ["Claude Fable", "Claude Opus", "Claude Sonnet", "Claude Haiku"]

    private static func order(_ a: Entry, _ b: Entry) -> Bool {
        if a.model.provider != b.model.provider { return a.model.provider < b.model.provider }
        let ra = familyRank.firstIndex(of: a.family) ?? familyRank.count
        let rb = familyRank.firstIndex(of: b.family) ?? familyRank.count
        return ra != rb ? ra < rb : a.family < b.family
    }
}

extension [Int]: @retroactive Comparable {
    public static func < (lhs: [Int], rhs: [Int]) -> Bool { lhs.lexicographicallyPrecedes(rhs) }
}

// MARK: - Button

/// The model control in the composer. Quiet until hovered: a provider mark,
/// the short name, and a chevron.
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
                    ProviderMark(provider: current.provider)
                    Text(ModelCatalog.short(ModelCatalog.clean(current.name)))
                } else {
                    ProgressView().controlSize(.mini)
                    Text("Loading")
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.tertiary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(hovered || isOpen ? Theme.text : Theme.secondary)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(hovered || isOpen ? Theme.selected : .clear, in: .rect(cornerRadius: Radius.control, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovered = $0 }
        .animation(.snappy(duration: 0.18), value: isOpen)
        .help("Choose model")
        .accessibilityLabel("Model: \(chat.model?.name ?? "loading")")
    }
}

/// A provider's initial on a soft tint of its colour.
struct ProviderMark: View {
    let provider: String
    var size: CGFloat = 18

    var body: some View {
        let color = ProviderBadge.color(provider)
        Text(String(ProviderBadge.displayName(provider).prefix(1)))
            .font(.system(size: size * 0.55, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.18), in: .rect(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Panel

/// Floats beside the composer. The newest model of each family, with a
/// line on what it's for; older versions behind "More models"; search and
/// arrow keys throughout; thinking level at the foot.
struct ModelPanel: View {
    @Environment(AppModel.self) private var model
    let chat: ChatSession
    let close: () -> Void
    @ViewState private var query = ""
    @ViewState private var highlighted: String?
    @ViewState private var showOlder = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        let catalog = ModelCatalog(models: chat.availableModels, current: chat.model)
        let rows = visibleRows(catalog)

        VStack(alignment: .leading, spacing: 0) {
            search
                .padding(.horizontal, 6)
                .padding(.top, 6)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        if query.isEmpty {
                            ForEach(catalog.latest) { entry in row(entry, detailed: true) }
                            if !catalog.older.isEmpty {
                                moreToggle(count: catalog.older.count)
                                if showOlder {
                                    ForEach(catalog.older) { entry in row(entry, detailed: false) }
                                }
                            }
                        } else if rows.isEmpty {
                            Text("No models match “\(query)”")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 12)
                        } else {
                            ForEach(rows) { entry in row(entry, detailed: entry.summary != nil) }
                        }
                    }
                    .padding(6)
                }
                .scrollIndicators(.never)
                .frame(maxHeight: 420)
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: highlighted) { _, id in
                    if let id { withAnimation(.linear(duration: 0.08)) { proxy.scrollTo(id) } }
                }
            }

            if chat.thinkingLevels.count > 1 {
                thinking
            }
        }
        .frame(width: 312)
        .background(Theme.panel, in: .rect(cornerRadius: Radius.well, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.well, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08))
        )
        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
        .shadow(color: .black.opacity(0.35), radius: 30, y: 16)
        .onAppear {
            highlighted = chat.model?.id ?? catalog.latest.first?.id
            searchFocused = true
        }
        .onChange(of: query) { _, _ in highlighted = visibleRows(catalog).first?.id }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiary)
            TextField("Search models", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
                .onSubmit(pickHighlighted)
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) { close(); return .handled }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
    }

    private func row(_ entry: ModelCatalog.Entry, detailed: Bool) -> some View {
        let isCurrent = entry.model == chat.model
        let isHighlighted = entry.id == highlighted
        return Button {
            pick(entry.model)
        } label: {
            HStack(spacing: 10) {
                ProviderMark(provider: entry.model.provider, size: detailed ? 26 : 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.title)
                        .font(.system(size: 13, weight: detailed ? .medium : .regular))
                        .foregroundStyle(Theme.text)
                    if detailed {
                        Text(entry.summary ?? fallbackSummary(entry.model))
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .opacity(isCurrent ? 1 : 0)
            }
            .padding(.horizontal, 8)
            .frame(height: detailed ? 44 : 30)
            .background(isHighlighted ? Theme.selected : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { if $0 { highlighted = entry.id } }
        .help(helpText(entry.model))
        .id(entry.id)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private func moreToggle(count: Int) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { showOlder.toggle() }
        } label: {
            HStack(spacing: 6) {
                Text(showOlder ? "Fewer models" : "More models")
                Text("\(count)")
                    .foregroundStyle(Theme.tertiary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .rotationEffect(.degrees(showOlder ? 180 : 0))
            }
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
    }

    private var thinking: some View {
        HStack(spacing: 8) {
            Image(systemName: "brain")
                .font(.system(size: 12))
                .foregroundStyle(Theme.tertiary)
            Text("Thinking")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                ForEach(chat.thinkingLevels, id: \.self) { level in
                    let isOn = level == chat.thinkingLevel
                    Button {
                        withAnimation(.snappy(duration: 0.15)) { chat.setThinkingLevel(level) }
                    } label: {
                        Text(level.capitalized)
                            .font(.system(size: 11.5, weight: isOn ? .semibold : .regular))
                            .foregroundStyle(isOn ? Theme.text : Theme.tertiary)
                            .padding(.horizontal, 8)
                            .frame(height: 22)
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
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(Color.white.opacity(0.025))
    }

    // MARK: Behaviour

    private func visibleRows(_ catalog: ModelCatalog) -> [ModelCatalog.Entry] {
        let all = catalog.latest + catalog.older
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return catalog.latest + (showOlder ? catalog.older : []) }
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(q)
                || $0.model.modelID.localizedCaseInsensitiveContains(q)
                || ProviderBadge.displayName($0.model.provider).localizedCaseInsensitiveContains(q)
        }
    }

    private func move(_ step: Int) {
        let rows = visibleRows(ModelCatalog(models: chat.availableModels, current: chat.model))
        guard !rows.isEmpty else { return }
        let index = rows.firstIndex { $0.id == highlighted } ?? -step
        highlighted = rows[min(max(index + step, 0), rows.count - 1)].id
    }

    private func pickHighlighted() {
        let rows = visibleRows(ModelCatalog(models: chat.availableModels, current: chat.model))
        if let entry = rows.first(where: { $0.id == highlighted }) ?? rows.first { pick(entry.model) }
    }

    private func pick(_ option: PiModel) {
        chat.setModel(option)
        // New chats start on the model picked last.
        model.preferences.agent.defaultModel = option.id
        close()
    }

    /// Provider and context size, for families without a written summary.
    private func fallbackSummary(_ model: PiModel) -> String {
        let provider = ProviderBadge.displayName(model.provider)
        guard let window = model.contextWindow else { return provider }
        let size = window >= 1_000_000 ? "\(window / 1_000_000)M" : "\(window / 1000)K"
        return "\(provider) · \(size) context"
    }

    private func helpText(_ model: PiModel) -> String {
        var parts = [model.modelID]
        if let window = model.contextWindow {
            parts.append(window >= 1_000_000 ? "\(window / 1_000_000)M context" : "\(window / 1000)K context")
        }
        return parts.joined(separator: " · ")
    }

    static func shortName(_ model: PiModel) -> String {
        ModelCatalog.short(ModelCatalog.clean(model.name))
    }
}
