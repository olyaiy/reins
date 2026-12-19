import PiKit
import SwiftUI
@testable import ReinsCore

/// Turns Pi's flat model list into what a person wants to choose from:
/// the newest model of each family first, everything else one step away.
struct ModelCatalog {
    /// A class, so the many arrays and lookups that hold entries share one
    /// copy each instead of copying a dozen strings per move.
    final class Entry: Identifiable, Equatable {
        let model: PiModel
        /// Name without the "Claude " prefix or a "(latest)" suffix.
        let title: String
        let family: String
        let summary: String?
        /// The numbers in the title, worked out once for sorting.
        let version: [Int]
        /// Lowercased title, id and provider, for search.
        let searchText: String
        let id: String

        init(model: PiModel, title: String, family: String, summary: String?, version: [Int], searchText: String) {
            self.model = model
            self.title = title
            self.family = family
            self.summary = summary
            self.version = version
            self.searchText = searchText
            id = model.id
        }

        static func == (a: Entry, b: Entry) -> Bool { a === b || a.id == b.id }
    }

    let latest: [Entry]
    let older: [Entry]

    /// What a model contributes to any catalog, worked out once per model
    /// and shared by the catalog of everything and each provider's.
    struct Draft {
        let entry: Entry
        /// The name without its "(latest)" suffix or lab prefix.
        let cleanTitle: String
        let isAlias: Bool
    }

    static func drafts(_ models: [PiModel]) -> [Draft] {
        // Provider names, looked up once per provider rather than per model.
        var providerText: [String: String] = [:]
        return models.map { model in
            let isAlias = model.name.hasSuffix(" (latest)")
            let title = clean(model.name)
            let family = family(of: title, provider: model.provider)
            let short = short(title)
            let names = providerText[model.provider] ?? {
                let text = [model.provider, Provider.displayName(model.provider), Provider.named(model.provider).name]
                    .joined(separator: " ").lowercased()
                providerText[model.provider] = text
                return text
            }()
            let entry = Entry(
                model: model, title: short, family: family, summary: summary(for: family),
                version: version(short),
                searchText: (short + " " + model.modelID).lowercased() + " " + names
            )
            return Draft(entry: entry, cleanTitle: title, isAlias: isAlias)
        }
    }

    init(models: [PiModel], current: PiModel?) {
        self.init(drafts: Self.drafts(models), current: current)
    }

    init(drafts: [Draft], current: PiModel?) {
        // Pi lists both "Sonnet 4.5 (latest)" and the dated "Sonnet 4.5".
        // Keep the alias, which tracks the newest snapshot, and drop the rest.
        let aliased = Set(drafts.lazy.filter(\.isAlias).map(\.cleanTitle))
        let entries = drafts.compactMap { draft -> Entry? in
            if !draft.isAlias, aliased.contains(draft.cleanTitle), draft.entry.model != current { return nil }
            return draft.entry
        }

        var newest: [String: Entry] = [:]
        for entry in entries {
            if let best = newest[entry.family], best.version >= entry.version { continue }
            newest[entry.family] = entry
        }
        var latest = newest.values.sorted(by: Self.order)
        // By provider, then family, then newest first. Names are ranked once,
        // so the sort compares integers instead of strings.
        let rest = entries.filter { newest[$0.family] != $0 }
        let providerRank = Self.ranks(rest.map(\.model.provider))
        let familyRank = Self.ranks(rest.map(\.family))
        var older = rest
            .map { (provider: providerRank[$0.model.provider]!, family: familyRank[$0.family]!, entry: $0) }
            .sorted { a, b in
                if a.provider != b.provider { return a.provider < b.provider }
                if a.family != b.family { return a.family < b.family }
                return b.entry.version < a.entry.version
            }
            .map(\.entry)
        // The model in use is always one glance away.
        if let current, let index = older.firstIndex(where: { $0.model == current }) {
            latest.insert(older.remove(at: index), at: 0)
        }
        self.latest = latest
        self.older = older
    }

    /// Each distinct name's place in sorted order.
    private static func ranks(_ names: [String]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: Set(names).sorted().enumerated().map { ($1, $0) })
    }

    // MARK: Naming
    //
    // Model names are nearly always plain ASCII, where these work on the
    // bytes, several times quicker than walking characters. Anything else
    // takes the character path, with the same results.

    /// Drops a "(latest)" suffix, and the "Lab: " prefix routers add
    /// ("DeepSeek: DeepSeek V4.1 Flash"): the logo already says whose it is.
    static func clean(_ name: String) -> String {
        var name = name.hasSuffix(" (latest)") ? String(name.dropLast(" (latest)".count)) : name
        let ascii: Int?? = name.utf8.withContiguousStorageIfAvailable { bytes -> Int? in
            // The offset just past a lab prefix, or nil when there is none.
            var index = 0
            while index + 1 < bytes.count, index <= 24 {
                let byte = bytes[index]
                if byte >= 0x80 { return -1 }
                if byte == UInt8(ascii: ":"), bytes[index + 1] == UInt8(ascii: " ") { return index + 2 }
                if isDigit(byte) { return nil }
                index += 1
            }
            return nil
        }
        switch ascii {
        case .some(.some(let offset)) where offset >= 0:
            return String(name.utf8.dropFirst(offset))!
        case .some(.some):
            break // Not ASCII: the character path below.
        case .some(.none):
            return name
        case .none:
            break
        }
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
        if let fast = name.utf8.withContiguousStorageIfAvailable({ bytes -> String? in
            guard !bytes.contains(where: { $0 >= 0x80 }) else { return nil }
            var result = ""
            var start = 0
            var hasDigit = false
            for index in 0...bytes.count {
                if index == bytes.count || bytes[index] == UInt8(ascii: " ") {
                    if index > start, !hasDigit {
                        if !result.isEmpty { result += " " }
                        result += String(decoding: UnsafeBufferPointer(rebasing: bytes[start..<index]), as: UTF8.self)
                    }
                    start = index + 1
                    hasDigit = false
                } else if isDigit(bytes[index]) {
                    hasDigit = true
                }
            }
            return result.isEmpty ? provider : result
        }), let fast {
            return fast
        }
        let words = name.split(separator: " ").filter { !$0.contains(where: \.isNumber) }
        return words.isEmpty ? provider : words.joined(separator: " ")
    }

    /// Numbers in the name, compared in order: "5.5" beats "5", "4.6" beats "4.5".
    static func version(_ name: String) -> [Int] {
        if let fast = name.utf8.withContiguousStorageIfAvailable({ bytes -> [Int]? in
            guard !bytes.contains(where: { $0 >= 0x80 }) else { return nil }
            var numbers: [Int] = []
            var index = 0
            while index < bytes.count {
                guard isDigit(bytes[index]) else { index += 1; continue }
                var value = 0
                var overflow = false
                while index < bytes.count, isDigit(bytes[index]) {
                    let (times, o1) = value.multipliedReportingOverflow(by: 10)
                    let (sum, o2) = times.addingReportingOverflow(Int(bytes[index] - UInt8(ascii: "0")))
                    overflow = overflow || o1 || o2
                    value = sum
                    index += 1
                }
                if !overflow { numbers.append(value) }
            }
            return numbers
        }), let fast {
            return fast
        }
        return name.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9")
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
        let drafts = ModelCatalog.drafts(models)
        all = ModelCatalog(drafts: drafts, current: nil)
        var grouped: [String: [ModelCatalog.Draft]] = [:]
        var order: [String] = []
        for draft in drafts {
            let provider = draft.entry.model.provider
            if grouped[provider] == nil { order.append(provider) }
            grouped[provider, default: []].append(draft)
        }
        providers = order
        byProvider = grouped.mapValues { ModelCatalog(drafts: $0, current: nil) }
        searchable = all.latest + all.older
        entries = Dictionary(searchable.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// The list the cached index was built from. Holding it keeps its
    /// storage alive, so the same storage address always means the same list.
    private static var cache: (models: [PiModel], index: ModelIndex)?

    /// The index for this list of models, built only when the list changes.
    /// Every redraw passes the catalog's own array, so the check is whether
    /// it's the same storage: constant time, and never fooled by a change
    /// that keeps the count.
    static func of(_ models: [PiModel]) -> ModelIndex {
        if let cache, sameStorage(cache.models, models) { return cache.index }
        let index = ModelIndex(models)
        cache = (models, index)
        return index
    }

    private static func sameStorage(_ a: [PiModel], _ b: [PiModel]) -> Bool {
        a.count == b.count && a.withUnsafeBufferPointer { pa in
            b.withUnsafeBufferPointer { pb in pa.baseAddress == pb.baseAddress }
        }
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

/// Three columns: a rail of provider logos, the models with search on top,
/// and reasoning for the chat's model beside them. Favourites lead the rail;
/// providers that aren't connected wait behind the plus at its foot.
/// The search field holds the keys: type to filter, arrows move, Return
/// picks, ⌘1–⌘9 pick a row outright, Esc clears and then closes.
///
/// Drawn like a Finder list: square rows that run edge to edge, 13-point
/// type, the chosen row told apart by brightness and a check. It opens
/// where it was left: the same provider, search and scroll position.
struct ModelPanel: View {
    let models: [PiModel]
    let current: PiModel?
    var thinkingLevels: [String] = []
    var thinkingLevel = ""
    let pickModel: (PiModel) -> Void
    var pickThinking: (String) -> Void = { _ in }
    /// Saves an API key for a provider that isn't connected yet; nil hides those providers.
    var connect: ((_ provider: String, _ apiKey: String) throws -> Void)?
    /// Height available for the whole panel; the columns shrink to fit.
    var maxHeight: CGFloat = 480
    /// Starred model ids, in the order they were starred.
    var favourites: [String] = []
    /// Model ids used lately, newest first; shown under the favourites.
    var recents: [String] = []
    var toggleFavourite: ((PiModel) -> Void)?
    /// Goes up each time the picker opens. The panel is kept between
    /// openings, so this is what starts it afresh.
    var opened = 0
    let close: () -> Void

    @ViewState private var query = ""
    @ViewState private var provider: String?
    @ViewState private var highlighted: String?
    /// Set by the arrow keys only, so pointing at a row never scrolls the list.
    @ViewState private var scrollTarget: String?
    @ViewState private var showOlder = false
    @ViewState private var apiKey = ""
    @ViewState private var connectError: String?
    @ViewState private var justConnected: String?
    /// Search results narrowed to one provider; nil searches them all.
    @ViewState private var searchScope: String?
    @FocusState private var searchFocused: Bool
    /// The top row in view, kept outside SwiftUI's state so scrolling never
    /// rebuilds the panel.
    @ViewState private var topRow = ScrollPlace()

    /// Row height, Finder-like.
    static let rowHeight: CGFloat = 28

    var body: some View {
        let rows = visibleRows()

        VStack(spacing: 0) {
            HStack(spacing: 0) {
                rail
                Theme.hairline.frame(width: 1)
                VStack(spacing: 0) {
                    search
                    ScrollViewReader { proxy in
                        ScrollView {
                            // Only the rows on screen are built.
                            LazyVStack(alignment: .leading, spacing: 0) {
                                content(rows)
                            }
                            .scrollTargetLayout()
                            .padding(.vertical, 4)
                        }
                        .scrollPosition(id: topRow.binding, anchor: .top)
                        .scrollIndicators(.never)
                        .onChange(of: scrollTarget) { _, id in
                            if let id { withAnimation(.linear(duration: 0.08)) { proxy.scrollTo(id) } }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                Theme.hairline.frame(width: 1)
                details
                    .frame(width: 200)
            }
            .frame(height: columnHeight)
        }
        .frame(width: 640)
        .background(Theme.panel, in: .rect(cornerRadius: Self.corner, style: .continuous))
        .clipShape(.rect(cornerRadius: Self.corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
                .strokeBorder(Theme.ink.opacity(0.08))
        )
        .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
        .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
        .onKeyPress(.escape) { escape(); return .handled }
        .onAppear(perform: reopen)
        .onChange(of: opened) { _, _ in reopen() }
        .onDisappear(perform: remember)
        .onChange(of: query) { _, _ in highlighted = visibleRows().first?.id; remember() }
        .onChange(of: searchScope) { _, _ in highlighted = visibleRows().first?.id; remember() }
        .onChange(of: showOlder) { _, _ in remember() }
        .onChange(of: provider) { _, new in
            if topRow.restoring { topRow.restoring = false; return }
            // Choosing a provider in the rail while searching narrows the search.
            if !query.isEmpty { searchScope = new.flatMap { connectedProviders.contains($0) ? $0 : nil } }
            showOlder = false
            apiKey = ""
            connectError = nil
            highlighted = visibleRows().first?.id
            remember()
        }
    }

    private static let corner: CGFloat = 10

    /// Opens where it was left: the same provider, search and scroll
    /// position. The first time, on favourites or the model in use.
    private func reopen() {
        apiKey = ""
        connectError = nil
        let place = PickerPlace.shared
        if let saved = place.provider, saved == Self.favouritesKey ? toggleFavourite != nil : (connectedProviders.contains(saved) || saved == Self.connectKey) {
            if provider != saved { topRow.restoring = true }
            provider = saved
            query = place.query
            searchScope = place.searchScope.flatMap { connectedProviders.contains($0) ? $0 : nil }
            showOlder = place.showOlder
            topRow.id = place.topRow
        } else {
            query = ""
            searchScope = nil
            showOlder = false
            if toggleFavourite != nil, !favouriteEntries.isEmpty || !recentEntries.isEmpty {
                provider = Self.favouritesKey
            } else {
                provider = current.map(\.provider).flatMap { connectedProviders.contains($0) ? $0 : nil }
                    ?? connectedProviders.first
            }
        }
        let rows = visibleRows()
        highlighted = rows.contains { $0.id == current?.id } ? current?.id : rows.first?.id
        DispatchQueue.main.async { searchFocused = true }
    }

    /// Notes where the panel is, for the next time it opens.
    private func remember() {
        PickerPlace.shared.save(provider: provider, query: query, searchScope: searchScope,
                                showOlder: showOlder, topRow: topRow.id)
    }

    private var columnHeight: CGFloat {
        min(340, max(220, maxHeight))
    }

    // MARK: Search

    private var search: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.tertiary)
            TextField(searchScope.map { "Search \(Provider.named($0).name)" } ?? "Search models", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
                .onSubmit(pickHighlighted)
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) { escape(); return .handled }
                .onKeyPress(characters: .decimalDigits, phases: .down) { press in
                    guard press.modifiers.contains(.command), let digit = Int(press.characters), digit > 0 else { return .ignored }
                    pickNumbered(digit)
                    return .handled
                }
            if !query.isEmpty {
                IconButton(systemImage: "xmark.circle.fill", label: "Clear search", size: 24) {
                    query = ""
                    searchScope = nil
                    searchFocused = true
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .overlay(alignment: .bottom) {
            // The underline wakes up while you type.
            (searchFocused && !query.isEmpty ? Theme.secondary : Theme.hairline)
                .frame(height: 1)
                .animation(.easeOut(duration: 0.15), value: query.isEmpty)
        }
    }

    // MARK: Rail

    private var rail: some View {
        VStack(spacing: 0) {
            if toggleFavourite != nil {
                RailIcon(title: "Favourites and recent", isSelected: provider == Self.favouritesKey) {
                    Image(systemName: "star")
                        .font(.system(size: 13, weight: .medium))
                } action: { choose(Self.favouritesKey) }
                Theme.hairline.frame(height: 1).padding(.vertical, 4)
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(connectedProviders, id: \.self) { id in
                        RailIcon(title: Provider.named(id).name, isSelected: provider == id) {
                            ProviderLogo(provider: id, size: 15)
                        } action: { choose(id) }
                    }
                }
            }
            .scrollIndicators(.never)
            if connect != nil, !otherProviders.isEmpty {
                RailIcon(title: "Connect a provider", isSelected: isConnecting) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .regular))
                } action: { choose(Self.connectKey) }
            }
        }
        .padding(.vertical, 4)
        .frame(width: 48)
    }

    private var isConnecting: Bool {
        provider == Self.connectKey || provider.map { !connectedProviders.contains($0) && $0 != Self.favouritesKey } ?? false
    }

    private func choose(_ id: String) {
        provider = id
        searchFocused = true
    }

    // MARK: List

    @ViewBuilder private func content(_ rows: [ModelCatalog.Entry]) -> some View {
        if !query.isEmpty {
            providerFilter
            if rows.isEmpty {
                note(searchScope.map { "No \(Provider.named($0).name) models match “\(query)”" } ?? "No models match “\(query)”")
            } else {
                rowList(rows, showProvider: true)
            }
        } else if provider == Self.favouritesKey {
            let starred = favouriteEntries
            let recent = recentEntries
            if starred.isEmpty {
                note("Star a model to keep it here.")
            } else {
                rowList(starred)
            }
            if !recent.isEmpty {
                sectionLabel("Recent", icon: "clock")
                rowList(recent, numberedFrom: starred.count)
            }
        } else if provider == Self.connectKey {
            ForEach(otherProviders, id: \.self) { id in
                ProviderChoice(provider: id) { provider = id }
            }
        } else if let provider, !connectedProviders.contains(provider) {
            connectPrompt(provider)
        } else {
            let catalog = catalog(for: provider)
            rowList(catalog.latest)
            if !catalog.older.isEmpty {
                moreToggle(count: catalog.older.count)
                if showOlder {
                    rowList(catalog.older, numberedFrom: catalog.latest.count)
                }
            }
        }
    }

    private func rowList(_ entries: [ModelCatalog.Entry], numberedFrom start: Int = 0, showProvider: Bool = false) -> some View {
        ForEach(Array(entries.enumerated()), id: \.element.id) { offset, entry in
            let number = start + offset + 1
            ModelRow(
                entry: entry,
                showProvider: showProvider,
                shortcut: number <= 9 ? number : nil,
                isCurrent: entry.model.id == current?.id,
                isHighlighted: entry.id == highlighted,
                isFavourite: favourites.contains(entry.id),
                pick: { pick(entry.model) },
                point: { highlighted = entry.id },
                toggleFavourite: toggleFavourite.map { toggle in { toggle(entry.model) } }
            )
        }
    }

    private func sectionLabel(_ text: String, icon: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.tertiary)
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 3)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
    }

    private func moreToggle(count: Int) -> some View {
        MoreToggle(isOpen: showOlder, count: count) {
            withAnimation(.snappy(duration: 0.2)) { showOlder.toggle() }
        }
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

    // MARK: Details

    /// Reasoning for the chat's model on top; below, what the model you're
    /// pointing at can do.
    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            if thinkingLevels.count > 1 {
                VStack(spacing: 0) {
                    ForEach(Array(thinkingLevels.enumerated()), id: \.element) { index, level in
                        LevelRow(
                            title: Self.levelName(level), step: index, steps: thinkingLevels.count,
                            isSelected: level == thinkingLevel
                        ) {
                            pickThinking(level)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Spacer(minLength: 8)

            if let entry = highlighted.flatMap({ index.entries[$0] }) ?? current.flatMap({ index.entries[$0.id] }) {
                ModelFacts(entry: entry)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
                    .id(entry.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: highlighted)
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
        if provider == Self.connectKey { return [] }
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

    @ViewBuilder private var providerFilter: some View {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let counts = providerCounts(q)
        // One provider among the matches: nothing to narrow.
        if counts.count > 1 {
            let total = counts.reduce(0) { $0 + $1.count }
            ScrollView(.horizontal) {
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
    }

    // MARK: Keys

    private func move(_ step: Int) {
        let rows = visibleRows()
        guard !rows.isEmpty else { return }
        let index = rows.firstIndex { $0.id == highlighted } ?? -step
        highlighted = rows[min(max(index + step, 0), rows.count - 1)].id
        scrollTarget = highlighted
    }

    private func pickHighlighted() {
        let rows = visibleRows()
        if let entry = rows.first(where: { $0.id == highlighted }) ?? rows.first { pick(entry.model) }
    }

    private func pickNumbered(_ number: Int) {
        let rows = visibleRows()
        guard rows.indices.contains(number - 1) else { return }
        pick(rows[number - 1].model)
    }

    /// Esc clears the search first; a second Esc closes the picker.
    private func escape() {
        if query.isEmpty {
            close()
        } else {
            query = ""
            searchScope = nil
        }
    }

    private func pick(_ option: PiModel) {
        pickModel(option)
        close()
    }

    // MARK: Formatting

    static let favouritesKey = "★favourites"
    static let connectKey = "+connect"

    /// "1M" or "200K".
    static func contextSize(_ model: PiModel) -> String? {
        guard let window = model.contextWindow else { return nil }
        return window >= 1_000_000 ? "\(window / 1_000_000)M" : "\(window / 1000)K"
    }

    static func money(_ value: Double) -> String {
        value >= 1 || value == 0
            ? "$\(value.formatted(.number.precision(.fractionLength(0...2))))"
            : "$\(value.formatted(.number.precision(.fractionLength(2))))"
    }

    static func shortName(_ model: PiModel) -> String {
        ModelCatalog.short(ModelCatalog.clean(model.name))
    }
}

/// One spot on the rail: a logo or symbol on a square band that runs the
/// rail's width, filled for the one you're in. The name shows on hover.
private struct RailIcon<Icon: View>: View {
    let title: String
    let isSelected: Bool
    @ViewBuilder var icon: () -> Icon
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            icon()
                .foregroundStyle(isSelected || hovered ? Theme.text : Theme.tertiary)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .hoverFill(hovered, selected: isSelected, radius: 0)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A provider that isn't connected yet, listed behind the rail's plus.
private struct ProviderChoice: View {
    let provider: String
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        let info = Provider.named(provider)
        Button(action: action) {
            HStack(spacing: 11) {
                ProviderLogo(provider: provider, size: 16)
                    .foregroundStyle(hovered ? Theme.text : Theme.secondary)
                    .frame(width: 18)
                Text(info.name)
                    .font(.system(size: 13))
                    .foregroundStyle(hovered ? Theme.ink : Theme.nav)
                Spacer(minLength: 8)
                Text("Connect")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
                    .opacity(hovered ? 1 : 0)
            }
            .padding(.horizontal, 14)
            .frame(height: ModelPanel.rowHeight)
            .hoverFill(hovered, radius: 0)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help("Connect \(info.name)")
    }
}

/// "Show more" under a provider's newest models.
private struct MoreToggle: View {
    let isOpen: Bool
    let count: Int
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: isOpen ? "chevron.up" : "ellipsis")
                    .font(.system(size: 10.5, weight: .semibold))
                    .frame(width: 16)
                Text(isOpen ? "Show fewer" : "Show \(count) more")
                Spacer(minLength: 0)
            }
            .font(.system(size: 13))
            .foregroundStyle(hovered ? Theme.text : Theme.tertiary)
            .padding(.horizontal, 14)
            .frame(height: ModelPanel.rowHeight)
            .hoverFill(hovered, radius: 0)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

/// A reasoning level: a small meter that fills with the level, its name,
/// and a check on the one in use.
private struct LevelRow: View {
    let title: String
    let step: Int
    let steps: Int
    let isSelected: Bool
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                LevelMeter(filled: step, steps: steps, lit: isSelected || hovered)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected || hovered ? Theme.ink : Theme.nav)
                Spacer(minLength: 4)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .opacity(isSelected ? 1 : 0)
            }
            .padding(.horizontal, 14)
            .frame(height: ModelPanel.rowHeight)
            .hoverFill(hovered, selected: isSelected, radius: 0)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel("Reasoning \(title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Bars rising left to right; as many filled as the level is deep.
private struct LevelMeter: View {
    let filled: Int
    let steps: Int
    let lit: Bool

    var body: some View {
        let bars = max(1, steps - 1)
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<bars, id: \.self) { bar in
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(bar < filled ? (lit ? Theme.text : Theme.secondary) : Theme.ink.opacity(0.14))
                    .frame(width: 2, height: 3 + CGFloat(bar) * (9 / CGFloat(max(1, bars - 1))))
            }
        }
        .frame(width: 16, height: 12, alignment: .bottomLeading)
        .accessibilityHidden(true)
    }
}

/// What the model you're pointing at can do: context, vision and price,
/// each led by its icon.
private struct ModelFacts: View {
    let entry: ModelCatalog.Entry

    var body: some View {
        let model = entry.model
        let vision = model.input.contains("image")
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                ProviderLogo(provider: model.provider, size: 13)
                Text(entry.title)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .foregroundStyle(Theme.text)
            .padding(.bottom, 2)
            if let size = ModelPanel.contextSize(model) {
                fact("\(size) context", icon: "text.alignleft")
                    .help("Holds about \(size) tokens of conversation")
            }
            fact(vision ? "Sees images" : "Text only", icon: vision ? "eye" : "eye.slash")
            if let input = model.costInput, let output = model.costOutput {
                fact("\(ModelPanel.money(input)) in · \(ModelPanel.money(output)) out", icon: "dollarsign.circle")
                    .help("Price per million tokens")
            }
        }
        .font(.system(size: 11.5))
        .monospacedDigit()
        .foregroundStyle(Theme.meta)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fact(_ text: String, icon: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .frame(width: 13)
            Text(text).lineLimit(1)
        }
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
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(hovered ? Theme.text : Theme.tertiary)
                .frame(width: 24, height: 22)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(visible ? 1 : 0)
        .onHover { hovered = $0 }
        .help(isOn ? "Remove from favourites" : "Add to favourites")
        .accessibilityLabel(isOn ? "Remove from favourites" : "Add to favourites")
    }
}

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

/// One model: logo, name and a star, on a square row that runs the list's
/// width. Pointing at a row highlights it, the same highlight the arrow keys
/// move. ⌘1–⌘9 still pick the first nine rows; the numbers aren't drawn.
private struct ModelRow: View, Equatable {
    let entry: ModelCatalog.Entry
    /// In search results, which provider the model comes through.
    var showProvider = false
    /// ⌘1–⌘9 for the first nine rows.
    let shortcut: Int?
    let isCurrent: Bool
    let isHighlighted: Bool
    let isFavourite: Bool
    let pick: () -> Void
    let point: () -> Void
    let toggleFavourite: (() -> Void)?

    nonisolated static func == (a: ModelRow, b: ModelRow) -> Bool {
        a.entry.id == b.entry.id && a.showProvider == b.showProvider && a.shortcut == b.shortcut
            && a.isCurrent == b.isCurrent && a.isHighlighted == b.isHighlighted && a.isFavourite == b.isFavourite
            && (a.toggleFavourite == nil) == (b.toggleFavourite == nil)
    }

    var body: some View {
        // The star sits beside the row's button, not inside it, so starring
        // never picks the model.
        HStack(spacing: 2) {
            Button(action: pick) {
                HStack(spacing: 10) {
                    ProviderLogo(provider: entry.model.provider, size: 14)
                        .foregroundStyle(isCurrent || isHighlighted ? Theme.text : Theme.secondary)
                        .frame(width: 16)
                    Text(entry.title)
                        .font(.system(size: 13, weight: isCurrent ? .medium : .regular))
                        .foregroundStyle(isCurrent || isHighlighted ? Theme.ink : Theme.nav)
                        .lineLimit(1)
                    if showProvider {
                        Text(Provider.named(entry.model.provider).name)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if isCurrent {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.leading, 14)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.model.name)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
            .accessibilityHint(shortcut.map { "Command \($0)" } ?? "")

            if let toggleFavourite {
                FavouriteStar(isOn: isFavourite, visible: isHighlighted || isFavourite, toggle: toggleFavourite)
            }
        }
        .padding(.trailing, 8)
        .frame(height: ModelPanel.rowHeight)
        .hoverFill(isHighlighted, selected: isCurrent, radius: 0)
        .contentShape(.rect)
        .onHover { if $0 { point() } }
        .help(entry.model.modelID)
    }
}

/// The panel's top visible row, held by reference: the scroll view writes
/// it as it scrolls without SwiftUI rebuilding anything.
final class ScrollPlace {
    var id: String?
    /// Set while reopening, so putting the saved provider back doesn't
    /// clear the search and "show more" that came with it.
    var restoring = false
    var binding: Binding<String?> {
        Binding(get: { self.id }, set: { self.id = $0; PickerPlace.shared.scrolled(to: $0) })
    }
}

/// Where the model picker was when it last closed, kept for every chat
/// and across launches.
@MainActor
final class PickerPlace {
    static let shared = PickerPlace()
    private static let key = "modelPicker.place"

    private(set) var provider: String?
    private(set) var query = ""
    private(set) var searchScope: String?
    private(set) var showOlder = false
    private(set) var topRow: String?

    private struct Stored: Codable {
        var provider: String?
        var query: String
        var searchScope: String?
        var showOlder: Bool
        var topRow: String?
    }

    private init() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return }
        provider = stored.provider
        query = stored.query
        searchScope = stored.searchScope
        showOlder = stored.showOlder
        topRow = stored.topRow
    }

    /// Scrolling only notes the row; it's written with the next save, or
    /// shortly after scrolling stops.
    func scrolled(to row: String?) {
        guard row != topRow else { return }
        topRow = row
        pendingWrite?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.write() }
        pendingWrite = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }
    private var pendingWrite: DispatchWorkItem?

    private func write() {
        let stored = Stored(provider: provider, query: query, searchScope: searchScope, showOlder: showOlder, topRow: topRow)
        UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: Self.key)
    }

    func save(provider: String?, query: String, searchScope: String?, showOlder: Bool, topRow: String?) {
        guard provider != self.provider || query != self.query || searchScope != self.searchScope
                || showOlder != self.showOlder || topRow != self.topRow else { return }
        self.provider = provider
        self.query = query
        self.searchScope = searchScope
        self.showOlder = showOlder
        self.topRow = topRow
        write()
    }
}
