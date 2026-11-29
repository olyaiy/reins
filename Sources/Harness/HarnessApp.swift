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
                .frame(minWidth: 720, minHeight: 480)
        }
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Chat") { model.newChat() }
                    .keyboardShortcut("n")
            }
            CommandGroup(replacing: .sidebar) {
                Button("Toggle Sidebar") { model.toggleSidebar() }
                    .keyboardShortcut("s", modifiers: .control)
                Button("Search Chats") { model.startSearch() }
                    .keyboardShortcut("f")
                Button("Agent Config") { model.route = .agentConfig }
                    .keyboardShortcut(",", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environment(model)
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
    private(set) var chats: [ChatSession] = []
    var route: Route = .agentConfig {
        didSet { if case .chat(let id) = route { lastChatID = id } }
    }
    var sidebarVisibility = NavigationSplitViewVisibility.all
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

    init() {
        newChat()
        // Lets scripts and tests open the app with a first message.
        if let prompt = ProcessInfo.processInfo.environment["HARNESS_INITIAL_PROMPT"] {
            chats.first?.send(prompt)
        }
        if ProcessInfo.processInfo.environment["HARNESS_INITIAL_PAGE"] == "agent-config" {
            route = .agentConfig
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

    func toggleSidebar() {
        withAnimation {
            sidebarVisibility = sidebarVisibility == .detailOnly ? .all : .detailOnly
        }
    }

    func startSearch() {
        sidebarVisibility = .all
        isSearching = true
    }
}

/// Settings that persist between launches.
@MainActor
@Observable
final class Preferences {
    enum Appearance: String, Codable, CaseIterable, Identifiable {
        case system, light, dark
        var id: Self { self }
    }

    private struct Stored: Codable {
        var agent = AgentConfig()
        var executablePath = ""
        var workingDirectory = ""
        var appearance = Appearance.system
    }

    var agent: AgentConfig { didSet { save() } }
    var executablePath: String { didSet { save() } }
    var workingDirectory: String { didSet { save() } }
    var appearance: Appearance { didSet { save(); applyAppearance() } }

    private static let key = "preferences"

    init() {
        let stored = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) } ?? Stored()
        agent = stored.agent
        executablePath = stored.executablePath
        workingDirectory = stored.workingDirectory
        appearance = stored.appearance
    }

    func applyAppearance() {
        switch appearance {
        case .system: NSApp?.appearance = nil
        case .light: NSApp?.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp?.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func save() {
        let stored = Stored(
            agent: agent,
            executablePath: executablePath,
            workingDirectory: workingDirectory,
            appearance: appearance
        )
        UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: Self.key)
    }
}
