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
        // macOS thickens light text on dark backgrounds ("font smoothing"),
        // which makes ordinary text in the chat look almost bold. Off for
        // Reins only: an app-level preference, read as the process starts,
        // so it takes hold from the next launch.
        UserDefaults.standard.set(0, forKey: "AppleFontSmoothing")
        OverlayScrollers.install()
        ScrollBench.shared.listen(model: model)
        LiveReload.shared.start(
            with: UIRoot(make: ReinsUI.makeRootView),
            watch: LiveReload.isAvailable && UserDefaults.standard.object(forKey: "liveReload") as? Bool ?? true
        )
    }

    var body: some Scene {
        WindowGroup(id: "main") {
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
                Button("Toggle Panel") { model.togglePanel() }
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
                    Button("Measure Scrolling") { ScrollBench.shared.run(label: "menu") }
                        .keyboardShortcut("m", modifiers: [.command, .option])
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { model.route = .settings }
                    .keyboardShortcut(",")
            }
        }

        // Always one click away, from anywhere.
        MenuBarExtra {
            MenuBarMenu(model: model)
                .labelStyle(.titleAndIcon)
        } label: {
            MenuBarIcon()
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The menu bar icon. It's drawn as soon as Reins launches, even in the
/// background, when SwiftUI opens no window by itself; so it makes sure the
/// main window exists.
private struct MenuBarIcon: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(systemName: "steeringwheel")
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    let hasWindow = NSApp.windows.contains { $0.contentView != nil && $0.frame.width > 600 }
                    if !hasWindow { openWindow(id: "main") }
                }
            }
    }
}

/// The menu bar menu: start a chat, pick up a recent one, or bring Reins up.
private struct MenuBarMenu: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    private struct Recent: Identifiable {
        let id: String
        let title: String
        let open: () -> Void
    }

    /// Open and saved chats, most recently used first.
    private var recent: [Recent] {
        var items: [(Date, Recent)] = []
        for chat in model.chats where !chat.isUntouched {
            items.append((chat.lastActivity, Recent(id: chat.id.uuidString, title: chat.title) { [model] in model.route = .chat(chat.id) }))
        }
        for saved in model.closedSessions {
            items.append((saved.active, Recent(id: saved.path, title: model.title(of: saved)) { [model] in model.open(saved) }))
        }
        return items.sorted { $0.0 > $1.0 }.prefix(6).map(\.1)
    }

    var body: some View {
        Button { show(); model.newChat() } label: { Label("New Chat", systemImage: "plus") }
        let recent = recent
        if !recent.isEmpty {
            Divider()
            Text("Recent")
            ForEach(recent) { item in
                Button { show(); item.open() } label: {
                    Label(String(item.title.prefix(42)), systemImage: "bubble.left")
                }
            }
        }
        Divider()
        Button { show() } label: { Label("Open Reins", systemImage: "macwindow") }
        Button { show(); model.route = .settings } label: { Label("Settings…", systemImage: "gearshape") }
        Divider()
        Button { NSApp.terminate(nil) } label: { Label("Quit Reins", systemImage: "power") }
    }

    /// Brings the window forward, opening one if it was closed.
    private func show() {
        NSApp.activate()
        if let window = NSApp.windows.first(where: { $0.canBecomeMain && $0.contentView != nil && !($0 is NSPanel) }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
    }
}
