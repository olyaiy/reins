import AppKit
import Observation
import PiKit
import SwiftUI
@testable import ReinsCore
import ReinsUI

@main
struct ReinsApp: App {
    @ViewState private var model = AppModel()

    init() {
        LiveReload.shared.start(
            with: UIRoot(make: ReinsUI.makeRootView),
            watch: LiveReload.isAvailable && UserDefaults.standard.object(forKey: "liveReload") as? Bool ?? true
        )
    }

    var body: some Scene {
        WindowGroup {
            LiveRoot(model: model)
                .frame(minWidth: 900, minHeight: 540)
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
            CommandGroup(after: .toolbar) {
                if LiveReload.isAvailable {
                    Button("Reload UI") { LiveReload.shared.reloadNow() }
                        .keyboardShortcut("r")
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { model.route = .settings }
                    .keyboardShortcut(",")
            }
        }
    }
}
