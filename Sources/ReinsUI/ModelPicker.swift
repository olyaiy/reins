import PiKit
import SwiftUI
@testable import ReinsCore

/// Turns Pi's flat model list into what a person wants to choose from:
/// the newest model of each family first, everything else one step away.
struct ModelCatalog {
    struct Entry: Identifiable, Equatable {
        let model: PiModel
        /// Name without the "Claude " prefix or a "(latest)" suffix.
        let title: String
        let family: String
        let summary: String?
        /// The numbers in the title, worked out once for sorting.
        let version: [Int]
        /// Lowercased title, id and provider, for search.
        let searchText: String
        var id: String { model.id }

        static func == (a: Entry, b: Entry) -> Bool { a.model.id == b.model.id }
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
            let short = Self.short(title)
            return Entry(
                model: model, title: short, family: family, summary: Self.summary(for: family),
                version: Self.version(short),
                searchText: [short, model.modelID, model.provider, Provider.displayName(model.provider), Provider.named(model.provider).name]
                    .joined(separator: " ").lowercased()
            )
        }

        var newest: [String: Entry] = [:]
        for entry in entries {
            if let best = newest[entry.family], best.version >= entry.version { continue }
            newest[entry.family] = entry
        }
        var latest = newest.values.sorted(by: Self.order)
        var older = entries.filter { newest[$0.family] != $0 }
            .sorted { ($0.model.provider, $0.family, $1.version) < ($1.model.provider, $1.family, $0.version) }
        // The model in use is always one glance away.
        if let current, let index = older.firstIndex(where: { $0.model == current }) {
            latest.insert(older.remove(at: index), at: 0)
        }
        self.latest = latest
        self.older = older
    }

    // MARK: Naming

    /// Drops a "(latest)" suffix, and the "Lab: " prefix routers add
    /// ("DeepSeek: DeepSeek V4.1 Flash"): the logo already says whose it is.
    static func clean(_ name: String) -> String {
        var name = name.hasSuffix(" (latest)") ? String(name.dropLast(" (latest)".count)) : name
        if let colon = name.range(of: ": "), name.distance(from: name.startIndex, to: colon.lowerBound) <= 24,
           !name[..<colon.lowerBound].contains(where: \.isNumber) {
            name = String(name[colon.upperBound...])
        }
        return name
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

/// Every model, catalogued once. Building a catalog sorts and groups
/// hundreds of models, so it's done once per model list and reused across
/// redraws, hovers and reopenings, instead of several times per frame.
@MainActor
final class ModelIndex {
    let all: ModelCatalog
    let byProvider: [String: ModelCatalog]
    /// Providers with models, in the order Pi lists them.
    let providers: [String]
    let entries: [String: ModelCatalog.Entry]
    /// Every entry, newest families first, for search.
    let searchable: [ModelCatalog.Entry]

    private init(_ models: [PiModel]) {
        all = ModelCatalog(models: models, current: nil)
        var grouped: [String: [PiModel]] = [:]
        var order: [String] = []
        for model in models {
            if grouped[model.provider] == nil { order.append(model.provider) }
            grouped[model.provider, default: []].append(model)
        }
        providers = order
        byProvider = grouped.mapValues { ModelCatalog(models: $0, current: nil) }
        searchable = all.latest + all.older
        entries = Dictionary(searchable.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private static var cache: (key: Int, index: ModelIndex)?

    /// The index for this list of models, built only when the list changes.
    static func of(_ models: [PiModel]) -> ModelIndex {
        // A cheap fingerprint: the count plus a sample of ids. A changed
        // model list (a provider connected or removed) changes these.
        var hasher = Hasher()
        hasher.combine(models.count)
        for position in stride(from: 0, to: models.count, by: max(1, models.count / 16)) {
            hasher.combine(models[position].id)
        }
        hasher.combine(models.last?.id)
        let key = hasher.finalize()
        if let cache, cache.key == key { return cache.index }
        let index = ModelIndex(models)
        cache = (key, index)
        return index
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
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if chat.thinkingLevels.count > 1, !chat.thinkingLevel.isEmpty {
                        Text(ThinkingSlider.name(chat.thinkingLevel))
                            .foregroundStyle(Theme.tertiary)
                            .contentTransition(.opacity)
                    }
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
        .buttonStyle(PressableStyle())
        // The full name when there's room; the message box keeps its own
        // minimum width first, and the name shortens to make way.
        .fixedSize(horizontal: false, vertical: true)
        .onHover { hovered = $0 }
        .animation(.snappy(duration: 0.18), value: isOpen)
        // The full name, and whose it is, whatever fits on the button.
        .help(chat.model.map { "\($0.name) · \(Provider.named($0.provider).name)" } ?? "Choose model")
        .accessibilityLabel("Model: \(chat.model?.name ?? "loading")")
    }
}

/// A provider's logo on a soft square, or bare when small.
struct ProviderMark: View {
    let provider: String
    var size: CGFloat = 18

    var body: some View {
        if size >= 24 {
            ProviderLogo(provider: provider, size: size * 0.56)
                .foregroundStyle(Theme.text)
                .frame(width: size, height: size)
                .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
        } else {
            ProviderLogo(provider: provider, size: size * 0.8)
                .foregroundStyle(Theme.text)
                .frame(width: size, height: size)
        }
    }
}

// MARK: - Panel

/// Providers down a rail, models for the chosen one beside it. "All" shows
/// the newest model of every family; search always looks across everything.
struct ModelPanel: View {
    let models: [PiModel]
    let current: PiModel?
    var thinkingLevels: [String] = []
    var thinkingLevel = ""
    let pickModel: (PiModel) -> Void
    var pickThinking: (String) -> Void = { _ in }
    /// Saves an API key for a provider that isn't connected yet; nil hides those providers.
    var connect: ((_ provider: String, _ apiKey: String) throws -> Void)?
    /// Extra per-chat settings shown under the thinking control.
    var options: AnyView?
    /// Height available for the whole panel; the list shrinks to fit.
    var maxHeight: CGFloat = 480
    /// Starred model ids, in the order they were starred.
    var favourites: [String] = []
    /// Model ids used lately, newest first; shown under the favourites.
    var recents: [String] = []
    var toggleFavourite: ((PiModel) -> Void)?
    let close: () -> Void

    @ViewState private var query = ""
    @ViewState private var provider: String?
    @ViewState private var highlighted: String?
    @ViewState private var showOlder = false
    @ViewState private var showOptions = false
    @ViewState private var apiKey = ""
    @ViewState private var connectError: String?
    @ViewState private var justConnected: String?
    @ViewState private var showSearch = false
    /// Search results narrowed to one provider; nil searches them all.
    @ViewState private var searchScope: String?
    @FocusState private var searchFocused: Bool
    @FocusState private var panelFocused: Bool

    var body: some View {
        let rows = visibleRows()

        VStack(alignment: .leading, spacing: 0) {
            if showSearch {
                search
                    .padding(.horizontal, 6)
                    .padding(.top, 6)
            }

            HStack(alignment: .top, spacing: 0) {
                rail
                Theme.hairline.frame(width: 1).padding(.vertical, 4)
                ScrollViewReader { proxy in
                    ScrollView {
                        // Only the rows on screen are built.
                        LazyVStack(alignment: .leading, spacing: 2) {
                            content(rows)
                        }
                        .padding(6)
                    }
                    .scrollIndicators(.never)
                    .onChange(of: highlighted) { _, id in
                        if let id { withAnimation(.linear(duration: 0.08)) { proxy.scrollTo(id) } }
                    }
                }
            }
            .frame(height: listHeight)
            .clipped()
            .padding(.top, showSearch ? 6 : 0)

            if thinkingLevels.count > 1 || options != nil {
                footer
            }
        }
        .frame(width: 600)
        .background(Theme.panel, in: .rect(cornerRadius: Radius.well, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.well, style: .continuous)
                .strokeBorder(Theme.ink.opacity(0.08))
        )
        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
        .shadow(color: .black.opacity(0.35), radius: 30, y: 16)
        // Keys work without the search field: arrows move, Return picks,
        // Esc closes, and typing opens search with what was typed.
        .focusable()
        .focusEffectDisabled()
        .focused($panelFocused)
        .onKeyPress(.downArrow) { move(1); return .handled }
        .onKeyPress(.upArrow) { move(-1); return .handled }
        .onKeyPress(.return) { pickHighlighted(); return .handled }
        .onKeyPress(.escape) { close(); return .handled }
        .onKeyPress(characters: .alphanumerics, phases: .down) { press in
            guard !showSearch else { return .ignored }
            query = press.characters
            openSearch()
            return .handled
        }
        .onAppear {
            if toggleFavourite != nil, !favouriteEntries.isEmpty || !recentEntries.isEmpty {
                provider = Self.favouritesKey
            }
            highlighted = current?.id ?? visibleRows().first?.id
            panelFocused = true
        }
        .onChange(of: query) { _, _ in highlighted = visibleRows().first?.id }
        .onChange(of: searchScope) { _, _ in highlighted = visibleRows().first?.id }
        .onChange(of: provider) { _, new in
            // Choosing a provider in the rail while searching narrows the search.
            if !query.isEmpty { searchScope = new.flatMap { connectedProviders.contains($0) ? $0 : nil } }
            showOlder = false
            apiKey = ""
            connectError = nil
            highlighted = visibleRows().first?.id
        }
    }

    /// Search, footer and options take fixed room; the list gets the rest.
    private var listHeight: CGFloat {
        let fixed: CGFloat = (showSearch ? 46 : 6) + (thinkingLevels.count > 1 || options != nil ? 48 : 0) + (showOptions ? 106 : 0)
        return min(340, max(180, maxHeight - fixed))
    }

    // MARK: Parts

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.tertiary)
            TextField(searchScope.map { "Search \(Provider.named($0).name)" } ?? "Search all models", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
                .onSubmit(pickHighlighted)
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) { closeSearch(); return .handled }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
    }

    private func openSearch() {
        // Searching from a provider's list looks in that provider first.
        if let provider, connectedProviders.contains(provider) { searchScope = provider }
        withAnimation(.snappy(duration: 0.15)) { showSearch = true }
        DispatchQueue.main.async { searchFocused = true }
    }

    /// Esc in search clears and hides it; a second Esc closes the picker.
    private func closeSearch() {
        query = ""
        searchScope = nil
        withAnimation(.snappy(duration: 0.15)) { showSearch = false }
        panelFocused = true
    }

    private var rail: some View {
        ScrollView { railItems }
            .scrollIndicators(.never)
            .frame(width: 176)
    }

    private var railItems: some View {
        VStack(spacing: 1) {
            RailButton(title: "Search", isSelected: showSearch) {
                Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium))
            } action: { showSearch ? closeSearch() : openSearch() }
            if toggleFavourite != nil {
                RailButton(title: "Favourites", isSelected: provider == Self.favouritesKey) {
                    Image(systemName: "star").font(.system(size: 13, weight: .medium))
                } action: { provider = Self.favouritesKey }
            }
            RailButton(title: "All models", isSelected: provider == nil) {
                Image(systemName: "square.grid.2x2").font(.system(size: 13, weight: .medium))
            } action: { provider = nil }

            ForEach(connectedProviders, id: \.self) { id in
                RailButton(title: Provider.named(id).name, isSelected: provider == id) {
                    ProviderLogo(provider: id, size: 16)
                } action: { provider = id }
            }
            if connect != nil {
                Theme.hairline.frame(height: 1).padding(.horizontal, 10).padding(.vertical, 6)
                ForEach(otherProviders, id: \.self) { id in
                    RailButton(title: Provider.named(id).name, isSelected: provider == id, dimmed: true) {
                        ProviderLogo(provider: id, size: 16)
                    } action: { provider = id }
                }
            }
        }
        .padding(6)
    }

    @ViewBuilder private func content(_ rows: [ModelCatalog.Entry]) -> some View {
        if !query.isEmpty {
            providerFilter
            if rows.isEmpty {
                note(searchScope.map { "No \(Provider.named($0).name) models match “\(query)”" } ?? "No models match “\(query)”")
            } else {
                ForEach(rows) { entry in row(entry, detailed: true, showLogo: true, showProvider: true) }
            }
        } else if provider == Self.favouritesKey {
            let starred = favouriteEntries
            let recent = recentEntries
            if starred.isEmpty {
                note("Star a model to keep it here.")
            } else {
                ForEach(starred) { entry in row(entry, detailed: true, showLogo: true) }
            }
            if !recent.isEmpty {
                sectionLabel("Recent", icon: "clock")
                ForEach(recent) { entry in row(entry, detailed: true, showLogo: true) }
            }
        } else if let provider, !connectedProviders.contains(provider) {
            connectPrompt(provider)
        } else {
            let catalog = catalog(for: provider)
            ForEach(catalog.latest) { entry in row(entry, detailed: true, showLogo: provider == nil) }
            if !catalog.older.isEmpty {
                moreToggle(count: catalog.older.count)
                if showOlder {
                    ForEach(catalog.older) { entry in row(entry, detailed: false, showLogo: provider == nil) }
                }
            }
        }
    }

    @ViewBuilder private var header: some View {
        HStack(spacing: 8) {
            if let provider {
                ProviderLogo(provider: provider, size: 13)
                Text(Provider.named(provider).name)
                    .font(.system(size: 12, weight: .semibold))
            } else {
                Text("Newest from each family")
                    .font(.system(size: 12, weight: .semibold))
            }
            Spacer()
            Text("per 1M tokens")
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiary)
        }
        .foregroundStyle(Theme.nav)
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 4)
    }

    private func connectPrompt(_ id: String) -> some View {
        let info = Provider.named(id)
        return VStack(alignment: .leading, spacing: 12) {
            ProviderMark(provider: id, size: 40)
            if justConnected == id {
                VStack(alignment: .leading, spacing: 3) {
                    Label("\(info.name) is connected", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.success)
                    Text("Its models appear in new chats. Press ⌘N to start one.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.secondary)
                }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Connect \(info.name)").font(.system(size: 14, weight: .semibold))
                    Text("Paste an API key to use \(info.blurb.isEmpty ? "its models" : info.blurb.lowercased().hasSuffix("models") ? info.blurb : "its models") here.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.secondary)
                }
                HStack(spacing: 6) {
                    SecureField("API key", text: $apiKey)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
                        .onSubmit { save(id) }
                    Button { save(id) } label: {
                        Text("Connect")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Theme.window)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(Theme.text, in: .rect(cornerRadius: Radius.row, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if let connectError {
                    Text(connectError)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.danger)
                } else {
                    Text("Kept in your login keychain.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.tertiary)
                }
            }
        }
        .padding(14)
    }

    private func save(_ id: String) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        do {
            try connect?(id, key)
            apiKey = ""
            connectError = nil
            justConnected = id
        } catch {
            connectError = error.localizedDescription
        }
    }

    private var favouriteEntries: [ModelCatalog.Entry] {
        let entries = index.entries
        return favourites.compactMap { entries[$0] }
    }

    /// Up to five recently used models that aren't starred, starting with
    /// the one this chat is on.
    private var recentEntries: [ModelCatalog.Entry] {
        let entries = index.entries
        var ids = recents
        if let current { ids.insert(current.id, at: 0) }
        var seen = Set(favourites)
        return ids.compactMap { id -> ModelCatalog.Entry? in
            guard seen.insert(id).inserted else { return nil }
            return entries[id]
        }
        .prefix(5)
        .map { $0 }
    }

    private func sectionLabel(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Theme.tertiary)
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
    }

    private func row(_ entry: ModelCatalog.Entry, detailed: Bool, showLogo: Bool, showProvider: Bool = false) -> some View {
        ModelRow(
            entry: entry,
            showLogo: showLogo,
            showProvider: showProvider,
            isCurrent: entry.model.id == current?.id,
            isHighlighted: entry.id == highlighted,
            isFavourite: favourites.contains(entry.id),
            pick: { pick(entry.model) },
            toggleFavourite: toggleFavourite.map { toggle in { toggle(entry.model) } }
        )
        .equatable()
        .id(entry.id)
    }

    private func moreToggle(count: Int) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { showOlder.toggle() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "archivebox")
                    .font(.system(size: 11))
                Text(showOlder ? "Hide older models" : "\(count) older models")
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .rotationEffect(.degrees(showOlder ? 180 : 0))
            }
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .padding(.top, 2)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if thinkingLevels.count > 1 {
                    Label("Thinking", systemImage: "lightbulb")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                    ThinkingSlider(levels: thinkingLevels, selected: thinkingLevel) { level in
                        pickThinking(level)
                    }
                    .padding(.leading, 8)
                }
                Spacer(minLength: 0)
                if options != nil {
                    Button {
                        withAnimation(.snappy(duration: 0.18)) { showOptions.toggle() }
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(showOptions ? Theme.text : Theme.secondary)
                            .frame(width: 28, height: 28)
                            .background(showOptions ? Theme.selected : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
                            .contentShape(.rect)
                    }
                    .buttonStyle(PressableStyle())
                    .help("Chat options")
                    .accessibilityLabel("Chat options")
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .frame(height: 48)

            if showOptions, let options {
                options
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
        }
        .background(Theme.ink.opacity(0.025))
    }

    static func levelName(_ level: String) -> String {
        switch level {
        case "xhigh": "Extra high"
        default: level.capitalized
        }
    }

    // MARK: Data

    private var index: ModelIndex { ModelIndex.of(models) }

    private var connectedProviders: [String] { index.providers }

    private var otherProviders: [String] {
        let connected = Set(connectedProviders)
        return Provider.known.map(\.id).filter { !connected.contains($0) }
    }

    /// The catalog for a provider (or all), with the model in use moved up
    /// so it's always one glance away.
    private func catalog(for provider: String?) -> (latest: [ModelCatalog.Entry], older: [ModelCatalog.Entry]) {
        let index = self.index
        guard let catalog = provider.map({ index.byProvider[$0] }) ?? index.all else { return ([], []) }
        guard let current, let position = catalog.older.firstIndex(where: { $0.model.id == current.id }) else {
            return (catalog.latest, catalog.older)
        }
        var older = catalog.older
        let entry = older.remove(at: position)
        return ([entry] + catalog.latest, older)
    }

    private func visibleRows() -> [ModelCatalog.Entry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            let matches = searchMatches(q)
            guard let searchScope else { return matches }
            return matches.filter { $0.model.provider == searchScope }
        }
        if provider == Self.favouritesKey {
            return favouriteEntries + recentEntries
        }
        if let provider, !connectedProviders.contains(provider) { return [] }
        let scoped = catalog(for: provider)
        return scoped.latest + (showOlder ? scoped.older : [])
    }

    /// Every word must match somewhere: "gpt 5 mini", "sonnet openrouter".
    private func searchMatches(_ q: String) -> [ModelCatalog.Entry] {
        let words = q.split(separator: " ")
        return index.searchable.filter { entry in words.allSatisfy { entry.searchText.contains($0) } }
    }

    /// Providers among the matches, most matches first, for narrowing down.
    private func providerCounts(_ q: String) -> [(provider: String, count: Int)] {
        var counts: [String: Int] = [:]
        for entry in searchMatches(q) { counts[entry.model.provider, default: 0] += 1 }
        return counts.map { ($0.key, $0.value) }.sorted { ($1.count, $0.provider) < ($0.count, $1.provider) }
    }

    private var providerFilter: some View {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let counts = providerCounts(q)
        let total = counts.reduce(0) { $0 + $1.count }
        return ScrollView(.horizontal) {
            HStack(spacing: 4) {
                FilterChip(title: "All", count: total, provider: nil, isOn: searchScope == nil) { searchScope = nil }
                ForEach(counts, id: \.provider) { item in
                    FilterChip(title: Provider.named(item.provider).name, count: item.count, provider: item.provider,
                               isOn: searchScope == item.provider) {
                        searchScope = searchScope == item.provider ? nil : item.provider
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.never)
        .padding(.bottom, 4)
    }

    private func move(_ step: Int) {
        let rows = visibleRows()
        guard !rows.isEmpty else { return }
        let index = rows.firstIndex { $0.id == highlighted } ?? -step
        highlighted = rows[min(max(index + step, 0), rows.count - 1)].id
    }

    private func pickHighlighted() {
        let rows = visibleRows()
        if let entry = rows.first(where: { $0.id == highlighted }) ?? rows.first { pick(entry.model) }
    }

    private func pick(_ option: PiModel) {
        pickModel(option)
        close()
    }

    private func helpText(_ model: PiModel) -> String {
        var parts = [model.modelID]
        if let window = model.contextWindow {
            parts.append(window >= 1_000_000 ? "\(window / 1_000_000)M context" : "\(window / 1000)K context")
        }
        if let price = Self.price(model) { parts.append("\(price) per 1M tokens in · out") }
        return parts.joined(separator: " · ")
    }

    /// "$4 · $20": input and output price per million tokens.
    static func price(_ model: PiModel) -> String? {
        guard let input = model.costInput, let output = model.costOutput else { return nil }
        func format(_ value: Double) -> String {
            value >= 1 ? "$\(value.formatted(.number.precision(.fractionLength(0...2))))"
                : "$\(value.formatted(.number.precision(.fractionLength(2))))"
        }
        return "\(format(input)) · \(format(output))"
    }

    static let favouritesKey = "★favourites"

    /// "1M" or "200K".
    static func contextSize(_ model: PiModel) -> String? {
        guard let window = model.contextWindow else { return nil }
        return window >= 1_000_000 ? "\(window / 1_000_000)M" : "\(window / 1000)K"
    }

    /// "$2 input / $10 output", per million tokens.
    static func pricing(_ model: PiModel) -> String? {
        guard let input = model.costInput, let output = model.costOutput else { return nil }
        return "\(money(input)) input / \(money(output)) output"
    }

    private static func money(_ value: Double) -> String {
        value >= 1 || value == 0
            ? "$\(value.formatted(.number.precision(.fractionLength(0...2))))"
            : "$\(value.formatted(.number.precision(.fractionLength(2))))"
    }

    static func shortName(_ model: PiModel) -> String {
        ModelCatalog.short(ModelCatalog.clean(model.name))
    }
}

/// A provider row in the rail: logo, name, and a dot for the one you're in.
private struct RailButton<Icon: View>: View {
    let title: String
    let isSelected: Bool
    var dimmed = false
    @ViewBuilder var icon: () -> Icon
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon()
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isSelected {
                    Circle().fill(Theme.text).frame(width: 5, height: 5)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .foregroundStyle(isSelected || hovered ? Theme.text : dimmed ? Theme.tertiary : Theme.nav)
            .opacity(dimmed && !isSelected && !hovered ? 0.7 : 1)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .hoverFill(hovered)
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(PressableStyle(scale: 0.98))
        .onHover { hovered = $0 }
        .help(dimmed ? "\(title), not connected" : title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Star a model. Shown on the row you're pointing at, and always once starred.
private struct FavouriteStar: View {
    let isOn: Bool
    let visible: Bool
    let toggle: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: toggle) {
            Image(systemName: isOn ? "star.fill" : "star")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isOn ? Theme.live : hovered ? Theme.text : Theme.tertiary)
                .frame(width: 26, height: 26)
                .hoverFill(hovered)
                .contentShape(.rect)
                .symbolEffect(.bounce, value: isOn)
        }
        .buttonStyle(PressableStyle(scale: 0.85))
        .opacity(visible ? 1 : 0)
        .onHover { hovered = $0 }
        .help(isOn ? "Remove from favourites" : "Add to favourites")
        .accessibilityLabel(isOn ? "Remove from favourites" : "Add to favourites")
    }
}

/// The line under a model's name: context window, whether it has vision,
/// and price per million tokens. Each fact leads with its icon.
private struct ModelFacts: View {
    let model: PiModel

    var body: some View {
        let vision = model.input.contains("image")
        HStack(spacing: 14) {
            if let size = ModelPanel.contextSize(model) {
                fact(size, icon: "text.alignleft")
                    .help("\(size) token context window")
            }
            fact(vision ? "Vision" : "Text only", icon: vision ? "eye" : "eye.slash")
                .opacity(vision ? 1 : 0.75)
                .help(vision ? "Can see images you paste or attach" : "Only reads text; images won't be sent")
            if let price = ModelPanel.pricing(model) {
                Text(price)
                    .help("Price per million tokens")
            }
        }
        .font(.system(size: 12))
        .monospacedDigit()
        .foregroundStyle(Theme.meta)
        .lineLimit(1)
    }

    private func fact(_ text: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5))
            Text(text)
        }
    }
}

/// One model in the picker. Hover is kept here, so pointing at a row
/// redraws that row and nothing else.
/// One provider in the search filter: its logo, name and how many match.
private struct FilterChip: View {
    let title: String
    let count: Int
    let provider: String?
    let isOn: Bool
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let provider {
                    ProviderLogo(provider: provider, size: 11)
                } else {
                    Image(systemName: "square.grid.2x2").font(.system(size: 9.5, weight: .medium))
                }
                Text(title).lineLimit(1)
                Text("\(count)").foregroundStyle(Theme.tertiary).monospacedDigit()
            }
            .font(.system(size: 11.5, weight: isOn ? .semibold : .regular))
            .foregroundStyle(isOn ? Theme.text : Theme.secondary)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(isOn ? Theme.selected : hovered ? Theme.hover : .clear,
                        in: .rect(cornerRadius: Radius.mark, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct ModelRow: View, Equatable {
    let entry: ModelCatalog.Entry
    let showLogo: Bool
    /// In search results, which provider the model comes through.
    var showProvider = false
    let isCurrent: Bool
    /// Chosen with the arrow keys.
    let isHighlighted: Bool
    let isFavourite: Bool
    let pick: () -> Void
    let toggleFavourite: (() -> Void)?
    @ViewState private var hovered = false

    nonisolated static func == (a: ModelRow, b: ModelRow) -> Bool {
        a.entry.id == b.entry.id && a.showLogo == b.showLogo && a.showProvider == b.showProvider && a.isCurrent == b.isCurrent
            && a.isHighlighted == b.isHighlighted && a.isFavourite == b.isFavourite
            && (a.toggleFavourite == nil) == (b.toggleFavourite == nil)
    }

    var body: some View {
        let lit = hovered || isHighlighted
        // The star sits beside the row's button, not inside it, so starring
        // never picks the model.
        HStack(spacing: 4) {
            Button(action: pick) {
                HStack(spacing: 10) {
                    if showLogo {
                        ProviderLogo(provider: entry.model.provider, size: 15)
                            .foregroundStyle(isCurrent ? Theme.text : Theme.secondary)
                            .frame(width: 18)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 7) {
                            Text(entry.title)
                                .font(.system(size: 13.5, weight: isCurrent ? .semibold : .regular))
                                .foregroundStyle(isCurrent || lit ? Theme.ink : Theme.nav)
                                .lineLimit(1)
                            if showProvider {
                                Text(Provider.named(entry.model.provider).name)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(Theme.tertiary)
                                    .lineLimit(1)
                            }
                        }
                        ModelFacts(model: entry.model)
                    }
                    Spacer(minLength: 8)
                }
                .padding(.leading, 12)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(PressableStyle(scale: 0.985))
            .accessibilityLabel(entry.model.name)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            if let toggleFavourite {
                FavouriteStar(isOn: isFavourite, visible: lit || isFavourite, toggle: toggleFavourite)
            }
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.text)
                .opacity(isCurrent ? 1 : 0)
                .frame(width: 14)
                .padding(.trailing, 12)
                .accessibilityHidden(true)
        }
        .frame(height: 48)
        .hoverFill(lit)
        .contentShape(.rect)
        .onHover { hovered = $0 }
        .help(entry.model.modelID)
    }
}
