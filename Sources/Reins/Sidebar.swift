import PiKit
import SwiftUI

/// Sidebar on the window background, then one or two rounded wells:
/// the chat (or Agent Config) and, when open, the browser.
struct ContentView: View {
    @Environment(AppModel.self) private var model
    @ViewState private var dragStart: CGFloat?
    @ViewState private var sidebarDragStart: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            layout(width: geometry.size.width)
        }
        .foregroundStyle(Theme.text)
        .preferredColorScheme(Appearance.shared.isDark ? .dark : .light)
        .transaction { [scale = Appearance.shared.animationSpeed.scale] transaction in
            // Off: every change lands instantly. Otherwise stretch or shrink each animation.
            if scale == 0 {
                transaction.animation = nil
                transaction.disablesAnimations = true
            } else if scale != 1, let animation = transaction.animation {
                transaction.animation = animation.speed(1 / scale)
            }
        }
        .onAppear { Appearance.shared.watchSystemAppearance() }
        .background(WindowBackdrop())
        .background(WindowChrome())
        .ignoresSafeArea()
    }

    /// The chat well never gets narrower than this; the sidebar and the
    /// browser give up width first.
    private static let minimumChatWidth: CGFloat = 420

    private func sidebarWidth(in width: CGFloat) -> CGFloat {
        min(model.sidebarWidth, max(200, width * 0.32))
    }

    private func panelWidth(in width: CGFloat) -> CGFloat {
        let sidebar = model.sidebarVisible ? sidebarWidth(in: width) + Chrome.inset : 0
        let room = width - sidebar - Chrome.inset * 3 - Self.minimumChatWidth
        return max(300, min(model.panelWidth, room))
    }

    private func layout(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            if model.sidebarVisible {
                Sidebar()
                    .frame(width: sidebarWidth(in: width))
                    .transition(.move(edge: .leading))
                // The gap between the sidebar and the well is its resize handle.
                sidebarHandle
            }

            HStack(spacing: 0) {
                Group {
                    switch model.route {
                    case .chat(let id):
                        if let chat = model.chats.first(where: { $0.id == id }) {
                            ChatWell(chat: chat)
                                .id(chat.id)
                        }
                    case .agentConfig:
                        AgentConfigView()
                    case .appearance:
                        AppearancePage()
                    case .settings:
                        SettingsPage()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WellBackground())

                // The browser belongs to chats; other pages get the full width.
                if model.panelOpen, case .chat = model.route {
                    resizeHandle
                    BrowserWell()
                        .frame(width: panelWidth(in: width))
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(Chrome.inset)
            // The handle already provides the gap after the sidebar.
            .padding(.leading, model.sidebarVisible ? -Chrome.inset : 0)
        }
    }

    /// The sidebar's right edge can be dragged between 200 and 360 pt.
    private var sidebarHandle: some View {
        Color.clear
            .frame(width: Chrome.inset)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        let start = sidebarDragStart ?? model.sidebarWidth
                        sidebarDragStart = start
                        model.sidebarWidth = min(max(start + value.translation.width, 200), 360)
                    }
                    .onEnded { _ in sidebarDragStart = nil }
            )
            .accessibilityLabel("Resize sidebar")
    }

    /// The gap between the wells doubles as the resize handle.
    private var resizeHandle: some View {
        Capsule()
            .fill(Theme.ink.opacity(dragStart == nil ? 0.10 : 0.25))
            .frame(width: 4, height: 36)
            .frame(width: 8)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStart ?? model.panelWidth
                        dragStart = start
                        model.panelWidth = min(max(start - value.translation.width, 320), 960)
                    }
                    .onEnded { _ in dragStart = nil }
            )
            .accessibilityLabel("Resize browser")
    }
}

private struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @ViewState private var renaming: ChatSession?
    @ViewState private var renameText = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 0) {
            // The system traffic lights sit to the left of this row.
            HStack {
                Spacer()
                IconButton(systemImage: "sidebar.left", label: "Hide sidebar (⌘S)", size: 28) {
                    model.toggleSidebar()
                }
            }
            .frame(height: Chrome.headerHeight)
            .padding(.top, Chrome.inset)

            VStack(spacing: 1) {
                SidebarItem(icon: "plus", title: "New chat", shortcut: "⌘N") { model.newChat() }
                if model.isSearching {
                    searchField
                } else {
                    SidebarItem(icon: "magnifyingglass", title: "Search", shortcut: "⌘K") { model.startSearch() }
                }
            }
            .padding(.top, 14)

            Text(model.isSearching && !model.searchText.isEmpty ? "Results" : "Chats")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.tertiary)
                .padding(.leading, 10)
                .padding(.top, 20)
                .padding(.bottom, 6)

            ScrollView {
                VStack(spacing: 1) {
                    ForEach(entries) { entry in
                        switch entry.kind {
                        case .open(let chat):
                            ChatRow(
                                chat: chat,
                                isSelected: model.route == .chat(chat.id),
                                open: { model.route = .chat(chat.id) },
                                rename: {
                                    renameText = chat.title
                                    renaming = chat
                                },
                                close: { model.close(chat) }
                            )
                        case .saved(let saved):
                            SavedRow(session: saved) { model.open(saved) }
                        }
                    }
                }
            }
            .scrollIndicators(.never)

            VStack(spacing: 1) {
                SidebarItem(icon: "slider.horizontal.3", title: "Agent config", isSelected: model.route == .agentConfig) {
                    model.route = .agentConfig
                }
                SidebarItem(icon: "paintpalette", title: "Appearance", isSelected: model.route == .appearance) {
                    model.route = .appearance
                }
                SidebarItem(icon: "gearshape", title: "Settings", shortcut: "⌘,", isSelected: model.route == .settings) {
                    model.route = .settings
                }
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
        .alert("Rename Chat", isPresented: renameBinding) {
            TextField("Name", text: $renameText)
            Button("Rename") { renaming?.rename(renameText) }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// Open and saved chats in one list, most recently used first.
    private var entries: [SidebarEntry] {
        // A chat keeps one identity whether it's saved or open (its file),
        // so opening it doesn't make SwiftUI remove one row and insert another.
        let open = visibleChats.map { chat in
            SidebarEntry(id: chat.sessionFile.map { "file-\($0)" } ?? "open-\(chat.id)", date: chat.lastActivity, kind: .open(chat))
        }
        let saved = visibleSaved.map { SidebarEntry(id: "file-\($0.path)", date: $0.modified, kind: .saved($0)) }
        return (open + saved).sorted { $0.date > $1.date }
    }

    private var visibleSaved: [SavedSession] {
        let query = model.searchText.trimmingCharacters(in: .whitespaces)
        guard model.isSearching, !query.isEmpty else { return model.closedSessions }
        return model.closedSessions.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private var visibleChats: [ChatSession] {
        let query = model.searchText.trimmingCharacters(in: .whitespaces)
        guard model.isSearching, !query.isEmpty else { return model.chats }
        return model.chats.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private var searchField: some View {
        @Bindable var model = model
        return HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondary)
                .frame(width: 18)
            TextField("Search chats", text: $model.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .focused($searchFocused)
                .onExitCommand(perform: endSearch)
            Button(action: endSearch) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(Theme.tertiary)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("End search")
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(Theme.selected, in: .rect(cornerRadius: Radius.row, style: .continuous))
        .onAppear { searchFocused = true }
    }

    private func endSearch() {
        model.isSearching = false
        model.searchText = ""
    }

    private var renameBinding: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
    }
}

/// One icon-led row: an icon, a title, and an optional shortcut hint.
private struct SidebarItem: View {
    let icon: String
    let title: String
    var shortcut: String?
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SidebarItemLabel(icon: icon, title: title, shortcut: shortcut, isSelected: isSelected)
        }
        .buttonStyle(PressableStyle())
    }
}

private struct SidebarItemLabel: View {
    let icon: String
    let title: String
    var shortcut: String?
    let isSelected: Bool
    @ViewState private var hovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(isSelected ? Theme.text : Theme.secondary)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 13.5))
                .foregroundStyle(isSelected ? Theme.text : Theme.nav)
            Spacer(minLength: 0)
            if let shortcut {
                Text(shortcut)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(isSelected ? Theme.selected : hovered ? Theme.hover : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
        .contentShape(.rect)
        .onHover { hovered = $0 }
    }
}

private struct ChatRow: View {
    let chat: ChatSession
    let isSelected: Bool
    let open: () -> Void
    let rename: () -> Void
    let close: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        HStack(spacing: 8) {
            Text(chat.title)
                .font(.system(size: 13))
                .foregroundStyle(isSelected ? Theme.ink : Theme.nav)
                .lineLimit(1)
            Spacer(minLength: 0)
            if chat.isRunning {
                Circle()
                    .fill(Theme.live)
                    .frame(width: 6, height: 6)
                    .accessibilityLabel("Running")
            } else if hovered {
                Menu {
                    Button("Rename…", action: rename)
                    Button("Close Chat", action: close)
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(.rect)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(isSelected ? Theme.selected : hovered ? Theme.hover : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
        .contentShape(.rect)
        .onHover { hovered = $0 }
        .onTapGesture(perform: open)
    }
}

/// A chat saved by Pi that isn't open yet. Opening it resumes the session.
private struct SavedRow: View {
    let session: SavedSession
    let open: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8) {
                Text(session.title)
                    .font(.system(size: 13))
                    .foregroundStyle(hovered ? Theme.text : Theme.nav)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if hovered {
                    Text(session.modified, format: .relative(presentation: .numeric, unitsStyle: .narrow))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.tertiary)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .hoverFill(hovered)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle(scale: 0.985))
        .onHover { hovered = $0 }
        .help(session.workingDirectory.map { "Saved by Pi in \($0)" } ?? "Saved by Pi")
    }
}

private struct SidebarEntry: Identifiable {
    enum Kind {
        case open(ChatSession)
        case saved(SavedSession)
    }
    let id: String
    let date: Date
    let kind: Kind
}
