import AppKit
import Observation
import PiKit
import SwiftUI

enum Route: Hashable {
    case chat(ChatSession.ID)
    case agentConfig
    case appearance
    case settings
    case allChats
}

/// The open chats and what the window is showing. Each chat owns its own
/// agent process, so they run concurrently.
@MainActor
@Observable
final class AppModel {
    let preferences = Preferences()
    private(set) var chats: [ChatSession] = []
    /// Chats Pi has saved, including ones from the terminal and earlier launches.
    private(set) var savedSessions: [SavedSession] = []
    /// Images the next composer picks up on appear (set by a launch hook).
    var pendingAttachments: [ImageAttachment] = []
    var route: Route = .agentConfig {
        didSet {
            guard case .chat(let id) = route, id != lastChatID else { return }
            let previous = lastChatID
            lastChatID = id
            chatShown(id, previous: previous)
        }
    }
    var sidebarVisible = true
    var sidebarWidth: CGFloat = 236
    var panelOpen = false
    var panelWidth: CGFloat = 560
    var isSearching = false
    var searchText = ""
    /// What Pi can load (tools, MCP servers, skills, extensions); nil until asked.
    private(set) var capabilities: Capabilities?
    @ObservationIgnored private var loadingCapabilities = false
    private var lastChatID: ChatSession.ID?

    /// The chat on screen, or the one last on screen while another page is open.
    var currentChat: ChatSession? {
        chats.first { $0.id == lastChatID }
    }

    /// Every model the harness has credentials for.
    var availableModels: [PiModel] { HarnessCatalog.pi.models }

    // MARK: Sleeping chats

    /// How long a chat sits unused, off screen, before its process is shut
    /// down. Each Pi process holds 50 to 140 MB; a chat that's asleep holds
    /// only its transcript, and wakes in about a fifth of a second.
    static let sleepAfter: Duration = {
        let seconds = ProcessInfo.processInfo.environment["REINS_SLEEP_AFTER"].flatMap(Double.init) ?? 300
        return .milliseconds(Int(seconds * 1000))
    }()
    @ObservationIgnored private var sleepTimers: [ChatSession.ID: Task<Void, Never>] = [:]

    /// The chat just came on screen: start its process if it was asleep, so
    /// it's ready by the time you've typed, and let the one before rest.
    private func chatShown(_ id: ChatSession.ID, previous: ChatSession.ID?) {
        sleepTimers[id]?.cancel()
        sleepTimers[id] = nil
        chats.first { $0.id == id }?.wake()
        if let previous, let chat = chats.first(where: { $0.id == previous }) { scheduleSleep(chat) }
    }

    /// Puts the chat to sleep after a while, unless it's on screen or busy
    /// by then. A run that's still going reschedules when it settles.
    func scheduleSleep(_ chat: ChatSession) {
        sleepTimers[chat.id]?.cancel()
        sleepTimers[chat.id] = Task { [weak self, weak chat] in
            try? await Task.sleep(for: Self.sleepAfter)
            guard !Task.isCancelled, let self, let chat else { return }
            self.sleepTimers[chat.id] = nil
            guard chat.id != self.lastChatID, self.chats.contains(where: { $0 === chat }) else { return }
            chat.sleep()
        }
    }

    @ObservationIgnored private var keyMonitor: Any?

    init() {
        // Load the theme before any view draws, so the first frame uses it.
        _ = Appearance.shared
        LiveReload.shared.attach(self)
        addHermesIfOpenRouter()
        newChat()
        installShortcuts()
        refreshSaved()
        let environment = ProcessInfo.processInfo.environment
        // Hooks that let scripts open the app in a given state.
        if let prompt = environment["REINS_INITIAL_PROMPT"] {
            chats.first?.send(prompt)
        }
        switch environment["REINS_INITIAL_PAGE"] {
        case "agent-config": route = .agentConfig
        case "appearance": route = .appearance
        default: break
        }
        if let path = environment["REINS_ATTACH_IMAGE"], let image = ImageImport.fromFile(URL(fileURLWithPath: path)) {
            pendingAttachments = [image]
        }
        if let width = environment["REINS_SIDEBAR_WIDTH"].flatMap(Double.init) {
            sidebarWidth = min(max(width, 200), 360)
        }
        if let width = environment["REINS_PANEL_WIDTH"].flatMap(Double.init) {
            panelWidth = min(max(width, 320), 960)
        }
        restoreAfterRestart()
        resumeInterruptedWork()
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.saveWorkBeforeQuitting() }
        }
    }

    /// With OpenRouter connected, make its Hermes models available too.
    private func addHermesIfOpenRouter() {
        if NousPortal.isSignedIn { NousPortal.installExtension() }
        guard ProviderAccounts.connected().contains("openrouter") else { return }
        Task {
            if await NousResearch.addOpenRouterHermes() { reloadAgent() }
        }
    }

    // MARK: Restart

    private struct RestoreState: Codable {
        var chats: [String]
        var current: String?
        var page: String?
        var sidebarVisible: Bool
        var sidebarWidth: Double
        /// The window's frame and whether Reins was frontmost, so a new copy
        /// can take over exactly in place.
        var frame: String?
        var wasActive: Bool?
        /// The old window's number, so the new one can take its place in the
        /// window stack instead of jumping in front.
        var windowNumber: Int?
        /// Reins was hidden (⌘H): the new copy stays hidden too.
        var wasHidden: Bool?
        /// Unsent messages, by session file; "new" is the blank new chat.
        var drafts: [String: Draft]?
    }

    private struct Draft: Codable {
        var text: String
        var images: [ImageAttachment]
    }

    private static let restoreKey = "restoreAfterRestart"

    /// Remembers the open chats and the page, so a rebuilt app comes back
    /// where this one was.
    func saveForRestart() {
        let files = chats.filter { !$0.isUntouched }.compactMap(\.sessionFile)
        var current: String?
        var page: String?
        switch route {
        case .chat(let id): current = chats.first { $0.id == id }?.sessionFile
        case .agentConfig: page = "agent-config"
        case .appearance: page = "appearance"
        case .settings: page = "settings"
        case .allChats: page = "all-chats"
        }
        // The chat window, not the menu bar icon's tiny window or a panel.
        let window = NSApp.windows
            .filter { $0.isVisible && $0.contentView != nil && !($0 is NSPanel) && $0.frame.width >= 600 }
            .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        var drafts: [String: Draft] = [:]
        for chat in chats where !chat.draft.isEmpty || !chat.draftImages.isEmpty {
            guard let key = chat.isUntouched ? "new" : chat.sessionFile else { continue }
            drafts[key] = Draft(text: chat.draft, images: chat.draftImages)
        }
        let state = RestoreState(
            chats: files, current: current, page: page, sidebarVisible: sidebarVisible, sidebarWidth: sidebarWidth,
            frame: window.map { NSStringFromRect($0.frame) }, wasActive: NSApp.isActive,
            windowNumber: window?.windowNumber,
            wasHidden: NSApp.isHidden,
            drafts: drafts.isEmpty ? nil : drafts
        )
        UserDefaults.standard.set(try? JSONEncoder().encode(state), forKey: Self.restoreKey)
    }

    private func restoreAfterRestart() {
        guard let data = UserDefaults.standard.data(forKey: Self.restoreKey),
              let state = try? JSONDecoder().decode(RestoreState.self, from: data)
        else { return }
        UserDefaults.standard.removeObject(forKey: Self.restoreKey)
        Handoff.receive(frame: state.frame.map(NSRectFromString), activate: state.wasActive ?? false,
                        windowNumber: state.windowNumber, hidden: state.wasHidden ?? false, model: self)
        sidebarVisible = state.sidebarVisible
        sidebarWidth = state.sidebarWidth
        // Reopen only the chat on screen and any with an unsent draft. Every
        // open chat runs its own Pi process; the rest stay in the sidebar
        // and open in milliseconds when clicked.
        let wanted = Set([state.current].compactMap { $0 } + (state.drafts ?? [:]).keys.filter { $0 != "new" })
        for file in state.chats.reversed() where wanted.contains(file) {
            if let saved = SavedSessions.session(at: file) { open(saved, show: false) }
        }
        for (file, draft) in state.drafts ?? [:] where file != "new" {
            if let chat = chats.first(where: { $0.sessionFile == file }) {
                chat.draft = draft.text
                chat.draftImages = draft.images
            }
        }
        defer {
            if let draft = state.drafts?["new"] {
                if !chats.contains(where: \.isUntouched) { let page = route; newChat(); route = page }
                if let blank = chats.first(where: \.isUntouched) {
                    blank.draft = draft.text
                    blank.draftImages = draft.images
                }
            }
        }
        switch state.page {
        case "agent-config": route = .agentConfig
        case "appearance": route = .appearance
        case "settings": route = .settings
        case "all-chats": route = .allChats
        default:
            if let current = state.current, let chat = chats.first(where: { $0.sessionFile == current }) {
                route = .chat(chat.id)
            } else {
                newChat()
            }
        }
    }

    func newChat() {
        // Reuse the untouched chat, even while Pi is still starting, unless the
        // configuration changed since it started. Extra untouched chats go.
        let untouched = chats.filter(\.isUntouched)
        if let reusable = untouched.first(where: { $0.agent == preferences.agent && $0.harness == preferences.harness }) {
            for extra in untouched where extra !== reusable {
                extra.close()
                chats.removeAll { $0 === extra }
            }
            route = .chat(reusable.id)
            return
        }
        // The settings changed: start afresh, but keep what was being written.
        let carried = untouched.first { !$0.draft.isEmpty || !$0.draftImages.isEmpty }
        for stale in untouched {
            stale.close()
            chats.removeAll { $0 === stale }
        }
        var options = PiProcess.Options()
        options.agent = preferences.agent
        options.harness = preferences.harness
        options.agent.defaultModel = preferences.startingModel(for: preferences.harness)
        options.executablePath = preferences.executablePath
        if !preferences.workingDirectory.isEmpty {
            options.workingDirectory = URL(fileURLWithPath: preferences.workingDirectory)
        }
        let chat = ChatSession(options: options)
        configure(chat)
        if let carried {
            chat.draft = carried.draft
            chat.draftImages = carried.draftImages
        }
        chats.insert(chat, at: 0)
        route = .chat(chat.id)
    }

    // MARK: Harnesses

    /// Moves the blank new chat to another harness. The model carries over
    /// if that harness has it; otherwise the one last used there, otherwise
    /// its default. What's typed in the box stays.
    func switchHarness(to harness: Harness) {
        guard harness != preferences.harness else { return }
        let current = currentChat?.isUntouched == true ? currentChat : nil
        let models = harness.catalog.models
        let last = preferences.startingModel(for: harness)
        if let carried = current?.model?.id, models.contains(where: { $0.id == carried }) {
            preferences.setStartingModel(carried, for: harness)
        } else if !last.isEmpty, !models.isEmpty, !models.contains(where: { $0.id == last }) {
            // Gone from that harness since: fall back to its default.
            preferences.setStartingModel("", for: harness)
        }
        preferences.harness = harness
        newChat()
    }

    /// A model was picked in a chat: new chats on its harness start there.
    func rememberModel(_ id: String, for harness: Harness) {
        preferences.setStartingModel(id, for: harness)
    }

    /// True while the window shows the blank new chat.
    var currentChatIsUntouched: Bool {
        guard case .chat(let id) = route else { return false }
        return chats.first { $0.id == id }?.isUntouched ?? false
    }

    /// Saved chats that aren't already open.
    var closedSessions: [SavedSession] {
        let open = Set(chats.compactMap(\.sessionFile))
        return savedSessions.filter { !open.contains($0.path) }
    }

    func refreshSaved() {
        Task.detached(priority: .utility) {
            let sessions = SavedSessions.load()
            await MainActor.run { [weak self] in self?.savedSessions = sessions }
        }
    }

    /// Opens a saved chat: Pi resumes it and the transcript loads from its file.
    @discardableResult
    func open(_ saved: SavedSession, show: Bool = true) -> ChatSession {
        if let chat = chats.first(where: { $0.sessionFile == saved.path }) {
            if show { route = .chat(chat.id) }
            return chat
        }
        var options = PiProcess.Options()
        options.agent = preferences.agent
        options.harness = saved.harness
        options.executablePath = preferences.executablePath
        options.sessionFile = saved.path
        // Let Pi restore the model the chat was using instead of the default.
        options.agent.defaultModel = ""
        if let cwd = saved.workingDirectory, FileManager.default.fileExists(atPath: cwd) {
            options.workingDirectory = URL(fileURLWithPath: cwd)
        }
        // Keep its place in the sidebar: it hasn't been used just by opening it.
        let chat = ChatSession(options: options, title: title(of: saved), lastActivity: saved.active)
        configure(chat)
        chats.insert(chat, at: 0)
        if show { route = .chat(chat.id) } else { scheduleSleep(chat) }
        return chat
    }

    /// Every chat reports when it settles (to refresh the saved list) and
    /// when work starts or stops (to keep the record of work under way).
    private func configure(_ chat: ChatSession) {
        chat.onSettled = { [weak self, weak chat] in
            guard let self else { return }
            self.refreshSaved()
            if let chat, chat.id != self.lastChatID { self.scheduleSleep(chat) }
        }
        chat.onRunChange = { chat in
            RunJournal.shared.update(chat)
            // Chats on other harnesses live in those harnesses' folders;
            // note which ones are Reins chats so the sidebar lists them.
            if chat.harness != .pi, let file = chat.sessionFile { SavedSessions.remember(file, harness: chat.harness) }
        }
    }

    // MARK: Interrupted work

    /// Chats whose work was cut off last time: picked back up on their own
    /// if it was only a few minutes ago, otherwise left with a Continue
    /// button in the chat.
    private func resumeInterruptedWork() {
        for (path, stoppedAt) in RunJournal.shared.takeInterrupted() {
            guard let saved = SavedSessions.session(at: path) else { continue }
            let chat = open(saved, show: false)
            if Date().timeIntervalSince(stoppedAt) < Self.autoContinueWindow {
                chat.continueAfterInterruption()
            } else {
                chat.interruptedAt = stoppedAt
            }
        }
    }

    /// How recent a cut-off run has to be to continue without asking.
    static let autoContinueWindow: TimeInterval = 180

    /// Quitting with work under way: note it, and stop each run so Pi saves
    /// the step in progress, then give it a moment to write.
    private func saveWorkBeforeQuitting() {
        let running = chats.filter(\.isRunning)
        guard !running.isEmpty else { return }
        RunJournal.shared.markInterrupted()
        running.forEach { $0.stop() }
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
    }

    // MARK: Chat actions

    func title(of saved: SavedSession) -> String {
        preferences.chatNames[saved.path] ?? saved.title
    }

    func rename(_ chat: ChatSession, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        chat.rename(name)
        if let file = chat.sessionFile { preferences.chatNames[file] = name }
    }

    func rename(_ saved: SavedSession, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        preferences.chatNames[saved.path] = name
    }

    func togglePin(_ file: String) {
        if let index = preferences.pinnedChats.firstIndex(of: file) {
            preferences.pinnedChats.remove(at: index)
        } else {
            preferences.pinnedChats.insert(file, at: 0)
            preferences.archivedChats.remove(file)
        }
    }

    /// Archiving hides a chat from the list and closes it; the file stays.
    func toggleArchive(_ file: String) {
        if preferences.archivedChats.contains(file) {
            preferences.archivedChats.remove(file)
        } else {
            preferences.archivedChats.insert(file)
            preferences.pinnedChats.removeAll { $0 == file }
            if let chat = chats.first(where: { $0.sessionFile == file }) { close(chat) }
        }
    }

    /// Moves the session file to the Trash, so it can still be recovered.
    func delete(_ file: String) {
        if let chat = chats.first(where: { $0.sessionFile == file }) { close(chat) }
        try? FileManager.default.trashItem(at: URL(fileURLWithPath: file), resultingItemURL: nil)
        preferences.pinnedChats.removeAll { $0 == file }
        preferences.archivedChats.remove(file)
        preferences.chatNames[file] = nil
        savedSessions.removeAll { $0.path == file }
    }

    /// A new chat with the same history, made by Pi's fork.
    func duplicate(_ file: String, title: String, workingDirectory: String?) {
        var options = PiProcess.Options()
        options.agent = preferences.agent
        options.agent.defaultModel = ""
        options.harness = SavedSessions.harness(of: file)
        options.executablePath = preferences.executablePath
        options.forkFile = file
        if let cwd = workingDirectory, FileManager.default.fileExists(atPath: cwd) {
            options.workingDirectory = URL(fileURLWithPath: cwd)
        }
        let name = title + " copy"
        let chat = ChatSession(options: options, title: name)
        chat.rename(name)
        configure(chat)
        chats.insert(chat, at: 0)
        route = .chat(chat.id)
    }

    func close(_ chat: ChatSession) {
        sleepTimers[chat.id]?.cancel()
        sleepTimers[chat.id] = nil
        chat.close()
        chats.removeAll { $0.id == chat.id }
        if route == .chat(chat.id) {
            if let next = chats.first { route = .chat(next.id) } else { newChat() }
        }
    }

    /// The sidebar shortcut must work even while a text field has focus, where the menu
    /// key equivalent doesn't always reach the menu. A local monitor sees the
    /// key first and consumes it, so the toggle runs exactly once.
    private func installShortcuts() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            // Both Command-S and Control-S toggle the sidebar; there are no documents to save.
            guard flags == .control || flags == .command,
                  event.charactersIgnoringModifiers?.lowercased() == "s"
            else { return event }
            MainActor.assumeIsolated { self?.toggleSidebar() }
            return nil
        }
    }

    /// Restarts untouched chats so they pick up new credentials or settings.
    func reloadAgent() {
        // Sign-ins may have changed which models there are.
        HarnessCatalog.pi.invalidate()
        let fresh = chats.filter { $0.messages.isEmpty }
        for chat in fresh {
            chat.close()
            chats.removeAll { $0.id == chat.id }
        }
        let wasOnChat = if case .chat = route { true } else { false }
        let previous = route
        newChat()
        if !wasOnChat { route = previous }
    }

    /// Asks Pi what it can load. MCP servers connect to report their tools,
    /// so this runs in the background and is kept until asked again.
    func loadCapabilities(force: Bool = false) {
        guard force || capabilities == nil, !loadingCapabilities else { return }
        loadingCapabilities = true
        if force { capabilities = nil }
        let path = preferences.executablePath
        Task.detached(priority: .userInitiated) {
            let result = await Capabilities.load(executablePath: path)
            await MainActor.run { [weak self] in
                self?.capabilities = result
                self?.loadingCapabilities = false
            }
        }
    }

    func toggleSidebar() {
        withAnimation(.easeOut(duration: 0.12)) { sidebarVisible.toggle() }
    }

    func togglePanel() {
        withAnimation(.easeOut(duration: 0.14)) { panelOpen.toggle() }
    }

    func startSearch() {
        withAnimation(.easeOut(duration: 0.12)) { sidebarVisible = true }
        isSearching = true
    }
}

/// Settings that persist between launches.
@MainActor
@Observable
final class Preferences {
    private struct Stored: Codable {
        var agent = AgentConfig()
        var executablePath = ""
        var workingDirectory = ""
        /// Optional so settings saved before favourites existed still load.
        var favouriteModels: [String]?
        var recentModels: [String]?
        var pinnedChats: [String]?
        var archivedChats: [String]?
        var chatNames: [String: String]?
        var harness: Harness?
        var lastModels: [String: String]?
    }

    var agent: AgentConfig { didSet { save() } }
    /// Model ids ("provider/id") starred in the picker, in the order starred.
    var favouriteModels: [String] { didSet { save() } }
    /// Models picked in chats, most recent first.
    var recentModels: [String] { didSet { save() } }
    /// Session files pinned to the top of the sidebar, in pin order.
    var pinnedChats: [String] { didSet { save() } }
    /// Session files hidden from the main list but kept on disk.
    var archivedChats: Set<String> { didSet { save() } }
    /// Names given in Reins, by session file. Pi learns them too when the chat is open.
    var chatNames: [String: String] { didSet { save() } }
    /// The harness new chats run on.
    var harness: Harness { didSet { save() } }
    /// The model last picked on each harness, by harness id.
    var lastModels: [String: String] { didSet { save() } }

    /// The model a new chat on this harness starts with: the one picked
    /// there last (for Pi, its default model setting, which picking keeps
    /// up to date). Empty means the harness's own default.
    func startingModel(for harness: Harness) -> String {
        harness == .pi ? agent.defaultModel : lastModels[harness.rawValue] ?? ""
    }

    func setStartingModel(_ id: String, for harness: Harness) {
        if harness == .pi { agent.defaultModel = id } else { lastModels[harness.rawValue] = id.isEmpty ? nil : id }
    }

    func noteRecent(_ id: String) {
        var list = recentModels.filter { $0 != id }
        list.insert(id, at: 0)
        recentModels = Array(list.prefix(8))
    }

    func toggleFavourite(_ id: String) {
        if let index = favouriteModels.firstIndex(of: id) {
            favouriteModels.remove(at: index)
        } else {
            favouriteModels.append(id)
        }
    }
    var executablePath: String { didSet { save() } }
    var workingDirectory: String { didSet { save() } }

    private static let key = "preferences"

    init() {
        SettingsMigration.run()
        let stored = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) } ?? Stored()
        var loaded = stored.agent
        // Built-in tools became on by default; settings saved before that
        // stored them all off, so turn them on once.
        if !UserDefaults.standard.bool(forKey: "builtInToolsOnByDefault") {
            UserDefaults.standard.set(true, forKey: "builtInToolsOnByDefault")
            if loaded.enabledTools.isEmpty { loaded.enabledTools = Set(Capabilities.builtInTools) }
        }
        agent = loaded
        executablePath = stored.executablePath
        workingDirectory = stored.workingDirectory
        favouriteModels = stored.favouriteModels ?? []
        recentModels = stored.recentModels ?? []
        pinnedChats = stored.pinnedChats ?? []
        archivedChats = Set(stored.archivedChats ?? [])
        chatNames = stored.chatNames ?? [:]
        let saved = stored.harness ?? .pi
        harness = saved.isInstalled ? saved : .pi
        lastModels = stored.lastModels ?? [:]
    }

    private func save() {
        let stored = Stored(
            agent: agent,
            executablePath: executablePath,
            workingDirectory: workingDirectory,
            favouriteModels: favouriteModels,
            recentModels: recentModels,
            pinnedChats: pinnedChats,
            archivedChats: archivedChats.sorted(),
            chatNames: chatNames,
            harness: harness,
            lastModels: lastModels
        )
        UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: Self.key)
    }
}

/// The app was called Harness, with the bundle id local.harness. Settings
/// saved under that id move over once, the first time Reins starts.
enum SettingsMigration {
    @MainActor private static var done = false

    @MainActor static func run() {
        guard !done else { return }
        done = true
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "preferences") == nil,
              let old = UserDefaults(suiteName: "local.harness")?.persistentDomain(forName: "local.harness")
        else { return }
        for key in ["preferences", "appearance", "appearanceMode", "animationsOff"] {
            if let value = old[key] { defaults.set(value, forKey: key) }
        }
    }
}
