import AppKit
import Observation
import PiKit
import SwiftUI

@main
struct HarnessApp: App {
    @ViewState private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .frame(minWidth: 760, minHeight: 500)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1280, height: 820)
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Chat") { model.newChat() }
                    .keyboardShortcut("n")
            }
            CommandGroup(replacing: .sidebar) {
                Button("Toggle Sidebar") { model.toggleSidebar() }
                    .keyboardShortcut("s", modifiers: .control)
                Button("Toggle Browser") { model.togglePanel() }
                    .keyboardShortcut("\\")
                Button("Search Chats") { model.startSearch() }
                    .keyboardShortcut("k")
                Button("Agent Config") { model.route = .agentConfig }
                    .keyboardShortcut(",", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .preferredColorScheme(.dark)
        }
    }
}

enum Route: Hashable {
    case chat(ChatSession.ID)
    case agentConfig
}

/// The open chats and what the window is showing. Each chat owns its own
/// agent process, so they run concurrently.
@MainActor
@Observable
final class AppModel {
    let preferences = Preferences()
    let browser = BrowserModel()
    private(set) var chats: [ChatSession] = []
    var route: Route = .agentConfig {
        didSet { if case .chat(let id) = route { lastChatID = id } }
    }
    var sidebarVisible = true
    var panelOpen = false
    var panelWidth: CGFloat = 560
    var isSearching = false
    var searchText = ""
    private var lastChatID: ChatSession.ID?

    /// The chat on screen, or the one last on screen while another page is open.
    var currentChat: ChatSession? {
        chats.first { $0.id == lastChatID }
    }

    /// Every model the harness has credentials for.
    var availableModels: [PiModel] {
        chats.lazy.map(\.availableModels).first { !$0.isEmpty } ?? []
    }

    @ObservationIgnored private var keyMonitor: Any?

    init() {
        newChat()
        installShortcuts()
        let environment = ProcessInfo.processInfo.environment
        // Hooks that let scripts open the app in a given state.
        if let prompt = environment["HARNESS_INITIAL_PROMPT"] {
            chats.first?.send(prompt)
        }
        if environment["HARNESS_INITIAL_PAGE"] == "agent-config" {
            route = .agentConfig
        }
        if let address = environment["HARNESS_OPEN_BROWSER"] {
            panelOpen = true
            browser.load(address)
        }
    }

    func newChat() {
        // Reuse an untouched chat, unless the configuration changed since it started.
        if let empty = chats.first(where: { $0.messages.isEmpty && $0.status == .ready }) {
            if empty.agent == preferences.agent {
                route = .chat(empty.id)
                return
            }
            empty.close()
            chats.removeAll { $0.id == empty.id }
        }
        var options = PiProcess.Options()
        options.agent = preferences.agent
        options.executablePath = preferences.executablePath
        if !preferences.workingDirectory.isEmpty {
            options.workingDirectory = URL(fileURLWithPath: preferences.workingDirectory)
        }
        let chat = ChatSession(options: options)
        chats.insert(chat, at: 0)
        route = .chat(chat.id)
    }

    func close(_ chat: ChatSession) {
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

    func toggleSidebar() {
        withAnimation(.snappy(duration: 0.25)) { sidebarVisible.toggle() }
    }

    func togglePanel() {
        withAnimation(.snappy(duration: 0.25)) { panelOpen.toggle() }
    }

    func startSearch() {
        withAnimation(.snappy(duration: 0.25)) { sidebarVisible = true }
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
    }

    var agent: AgentConfig { didSet { save() } }
    var executablePath: String { didSet { save() } }
    var workingDirectory: String { didSet { save() } }

    private static let key = "preferences"

    init() {
        let stored = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) } ?? Stored()
        agent = stored.agent
        executablePath = stored.executablePath
        workingDirectory = stored.workingDirectory
    }

    private func save() {
        let stored = Stored(agent: agent, executablePath: executablePath, workingDirectory: workingDirectory)
        UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: Self.key)
    }
}
