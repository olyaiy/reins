import PiKit
import SwiftUI
@testable import ReinsCore

/// Sidebar on the window background, then one or two rounded wells:
/// the chat (or Agent Config) and, when open, the side panel.
struct ContentView: View {
    @Environment(AppModel.self) private var model
    @ViewState private var dragStart: CGFloat?
    @ViewState private var sidebarDragStart: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            let scale = DesignValues.shared.scale
            let width = geometry.size.width / scale
            layout(width: width)
                .frame(width: width, height: geometry.size.height / scale)
                .scaleEffect(scale, anchor: .topLeading)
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
        .background(WindowChrome(scale: DesignValues.shared.scale))
        .ignoresSafeArea()
    }

    /// The chat well never gets narrower than this; the sidebar and the
    /// side panel give up width first.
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
                    case .allChats:
                        AllChatsPage()
                    }
                }
                // The chat side gives way before the panel is pushed off-window.
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .background(WellBackground())

                // The panel belongs to chats; other pages get the full width.
                if model.panelOpen, case .chat = model.route {
                    resizeHandle
                    ArtifactsWell()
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
    /// Sidebar and page share one shade; a full-height hairline marks the edge,
    /// a little brighter while it's being dragged.
    private var sidebarHandle: some View {
        Color.clear
            .frame(width: Chrome.inset)
            .frame(maxHeight: .infinity)
            .overlay {
                Rectangle()
                    .fill(Theme.ink.opacity(sidebarDragStart == nil ? 0.07 : 0.16))
                    .frame(width: 1)
            }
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
            .accessibilityLabel("Resize side panel")
    }
}

private struct Sidebar: View {
    @Environment(AppModel.self) private var model
    /// The row being renamed in place, by entry id.
    @ViewState private var editing: String?
    @ViewState private var editText = ""
    @ViewState private var showArchived = false
    @AppStorage("sidebar.chatsCollapsed") private var chatsCollapsed = false
    private static let visibleChats = 9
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
                // Never drawn as selected: the empty chat itself shows you're on a new one.
                SidebarItem(icon: "plus", title: "New chat", shortcut: "⌘N") { model.newChat() }
                if model.isSearching {
                    searchField
                } else {
                    SidebarItem(icon: "magnifyingglass", title: "Search", shortcut: "⌘K") { model.startSearch() }
                }
            }
            .padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    let all = entries
                    let pinned = all.filter { $0.isPinned && !$0.isArchived }
                    let rest = all.filter { !$0.isPinned && !$0.isArchived }
                    let archived = all.filter(\.isArchived)
                    if !pinned.isEmpty {
                        listHeading("Pinned")
                        ForEach(pinned) { row(for: $0) }
                    }
                    if model.isSearching && !model.searchText.isEmpty {
                        listHeading("Results")
                        ForEach(rest) { row(for: $0) }
                    } else {
                        chatsHeading(count: rest.count)
                        if !chatsCollapsed {
                            // Nine at a time; the rest scroll, and the whole
                            // history has its own page.
                            if rest.count > Self.visibleChats {
                                let rowHeight = DesignValues.shared.number("sidebar.chatRowHeight") + 1
                                // No scroll bar or track: the last row fades out to
                                // show there's more, and the list scrolls under it.
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 1) { ForEach(rest) { row(for: $0) } }
                                        .padding(.bottom, 10)
                                        .background(NoScroller())
                                }
                                .scrollIndicators(.never)
                                .frame(height: rowHeight * CGFloat(Self.visibleChats) - 1)
                                .mask {
                                    VStack(spacing: 0) {
                                        Color.black
                                        LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                                            .frame(height: 22)
                                    }
                                }
                                SidebarItem(icon: "list.bullet", title: "All chats", shortcut: "\(rest.count)",
                                            isSelected: model.route == .allChats) { model.route = .allChats }
                                    .padding(.top, 4)
                            } else {
                                ForEach(rest) { row(for: $0) }
                            }
                        }
                    }
                    if !archived.isEmpty {
                        Button {
                            withAnimation(.snappy(duration: 0.2)) { showArchived.toggle() }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "archivebox").font(.system(size: 11))
                                Text("Archived")
                                Text("\(archived.count)").foregroundStyle(Theme.tertiary)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 8, weight: .bold))
                                    .rotationEffect(.degrees(showArchived ? 90 : 0))
                                Spacer(minLength: 0)
                            }
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .hoverHighlight()
                            .contentShape(.rect)
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.top, 12)
                        if showArchived {
                            ForEach(archived) { row(for: $0).opacity(0.75) }
                        }
                    }
                }
                .background(NoScroller())
            }
            .scrollIndicators(.never)
            .padding(.top, 8)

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
    }

    /// Open and saved chats in one list, most recently used first.
    private var entries: [SidebarEntry] {
        // A chat keeps one identity whether it's saved or open (its file),
        // so opening it doesn't make SwiftUI remove one row and insert another.
        let prefs = model.preferences
        let open = visibleChats.map { chat in
            SidebarEntry(
                id: chat.sessionFile.map { "file-\($0)" } ?? "open-\(chat.id)",
                date: chat.lastActivity, kind: .open(chat), title: chat.title, file: chat.sessionFile,
                isPinned: chat.sessionFile.map(prefs.pinnedChats.contains) ?? false,
                isArchived: chat.sessionFile.map(prefs.archivedChats.contains) ?? false
            )
        }
        let saved = visibleSaved.map { saved in
            SidebarEntry(
                id: "file-\(saved.path)", date: saved.active, kind: .saved(saved), title: model.title(of: saved),
                file: saved.path, isPinned: prefs.pinnedChats.contains(saved.path), isArchived: prefs.archivedChats.contains(saved.path)
            )
        }
        let pinOrder = Dictionary(uniqueKeysWithValues: prefs.pinnedChats.enumerated().map { ($1, $0) })
        return (open + saved).sorted { a, b in
            // Pinned chats keep the order they were pinned in.
            if let x = a.file.flatMap({ pinOrder[$0] }), let y = b.file.flatMap({ pinOrder[$0] }) { return x < y }
            return a.date > b.date
        }
    }

    private var visibleSaved: [SavedSession] {
        let query = model.searchText.trimmingCharacters(in: .whitespaces)
        guard model.isSearching, !query.isEmpty else { return model.closedSessions }
        return model.closedSessions.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private var visibleChats: [ChatSession] {
        let query = model.searchText.trimmingCharacters(in: .whitespaces)
        // An untouched new chat lives behind the New chat button, not in the list.
        let chats = model.chats.filter { !$0.isUntouched }
        guard model.isSearching, !query.isEmpty else { return chats }
        return chats.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    /// "Chats", which folds the list away. Hovering brightens it; a hover
    /// fill could stay behind when the list below it changes under the pointer.
    private func chatsHeading(count: Int) -> some View {
        ChatsHeading(collapsed: chatsCollapsed, count: count) {
            withAnimation(.snappy(duration: 0.2)) { chatsCollapsed.toggle() }
        }
    }

    private func listHeading(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.tertiary)
            .padding(.leading, 10)
            .padding(.top, 12)
            .padding(.bottom, 6)
    }

    @ViewBuilder private func row(for entry: SidebarEntry) -> some View {
        let chat: ChatSession? = if case .open(let chat) = entry.kind { chat } else { nil }
        let saved: SavedSession? = if case .saved(let saved) = entry.kind { saved } else { nil }
        ChatListRow(
            title: entry.title,
            date: saved?.active,
            isSelected: chat.map { model.route == .chat($0.id) } ?? false,
            isRunning: chat?.isRunning ?? false,
            isPinned: entry.isPinned,
            isArchived: entry.isArchived,
            hasFile: entry.file != nil,
            isEditing: editing == entry.id,
            editText: $editText,
            open: {
                if let chat { model.route = .chat(chat.id) } else if let saved { model.open(saved) }
            },
            startRename: {
                editText = entry.title
                editing = entry.id
            },
            commitRename: {
                if editing == entry.id {
                    if let chat { model.rename(chat, to: editText) } else if let saved { model.rename(saved, to: editText) }
                }
                editing = nil
            },
            cancelRename: { editing = nil },
            pin: { if let file = entry.file { model.togglePin(file) } },
            duplicate: {
                if let file = entry.file {
                    model.duplicate(file, title: entry.title, workingDirectory: saved?.workingDirectory)
                }
            },
            archive: { if let file = entry.file { model.toggleArchive(file) } },
            delete: {
                if let file = entry.file { model.delete(file) } else if let chat { model.close(chat) }
            }
        )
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
                .font(.system(size: DesignValues.shared.number("sidebar.itemTextSize")))
                .foregroundStyle(isSelected ? Theme.text : Theme.nav)
            Spacer(minLength: 0)
            if let shortcut {
                Text(shortcut)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: DesignValues.shared.number("sidebar.itemRowHeight"))
        .background(isSelected ? Theme.selected : hovered ? Theme.hover : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
        .contentShape(.rect)
        .onHover { hovered = $0 }
    }
}

/// One chat in the sidebar, open or saved. Click to open; the menu (or a
/// right-click) pins, renames in place, duplicates, archives or deletes.
private struct ChatListRow: View {
    let title: String
    let date: Date?
    let isSelected: Bool
    let isRunning: Bool
    let isPinned: Bool
    let isArchived: Bool
    let hasFile: Bool
    let isEditing: Bool
    @Binding var editText: String
    let open: () -> Void
    let startRename: () -> Void
    let commitRename: () -> Void
    let cancelRename: () -> Void
    let pin: () -> Void
    let duplicate: () -> Void
    let archive: () -> Void
    let delete: () -> Void
    @ViewState private var hovered = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            if isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(Theme.tertiary)
                    .rotationEffect(.degrees(45))
            }
            if isEditing {
                TextField("Name", text: $editText)
                    .textFieldStyle(.plain)
                    .font(.system(size: DesignValues.shared.number("sidebar.chatTextSize")))
                    .focused($fieldFocused)
                    .onSubmit(commitRename)
                    .onExitCommand(perform: cancelRename)
                    .onAppear { fieldFocused = true }
                    .onChange(of: fieldFocused) { _, focused in if !focused { commitRename() } }
            } else {
                Text(title)
                    .font(.system(size: DesignValues.shared.number("sidebar.chatTextSize")))
                    // A step quieter than the nav above, so the list reads as content.
                    .foregroundStyle(isSelected ? Theme.ink : hovered ? Theme.text : Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if isRunning && !(hovered && !isEditing) {
                LiveSpinner(size: 11)
            } else if hovered && !isEditing {
                Menu { menuItems.menuIcons() } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(.rect)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .hoverHighlight(radius: 5)
                .accessibilityLabel("More")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: DesignValues.shared.number("sidebar.chatRowHeight"))
        .background(
            isEditing ? Theme.ink.opacity(0.06) : isSelected ? Theme.selected : hovered ? Theme.hover : .clear,
            in: .rect(cornerRadius: Radius.row, style: .continuous)
        )
        .overlay {
            if isEditing {
                RoundedRectangle(cornerRadius: Radius.row, style: .continuous).strokeBorder(Theme.ink.opacity(0.18))
            }
        }
        .contentShape(.rect)
        .onHover { hovered = $0 }
        .onTapGesture { if !isEditing { open() } }
        .contextMenu { menuItems.menuIcons() }
        .animation(.easeOut(duration: 0.12), value: hovered)
    }

    @ViewBuilder private var menuItems: some View {
        if hasFile {
            Button(action: pin) {
                Label(isPinned ? "Unpin" : "Pin", systemImage: isPinned ? "pin.slash" : "pin")
            }
        }
        Button(action: startRename) { Label("Rename", systemImage: "pencil") }
        if hasFile {
            Button(action: duplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
            Divider()
            Button(action: archive) {
                Label(isArchived ? "Unarchive" : "Archive", systemImage: isArchived ? "tray.and.arrow.up" : "archivebox")
            }
            Button(role: .destructive, action: delete) { Label("Delete", systemImage: "trash") }
        } else {
            Divider()
            Button(role: .destructive, action: delete) { Label("Close", systemImage: "xmark") }
        }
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
    let title: String
    /// The session file, once there is one.
    let file: String?
    let isPinned: Bool
    let isArchived: Bool
}

private struct ChatsHeading: View {
    let collapsed: Bool
    let count: Int
    let toggle: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text("Chats")
                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .bold))
                    .rotationEffect(.degrees(collapsed ? 0 : 90))
                Spacer(minLength: 0)
                if collapsed { Text("\(count)").monospacedDigit() }
            }
            .font(.system(size: 11.5))
            .foregroundStyle(hovered ? Theme.secondary : Theme.tertiary)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .accessibilityLabel(collapsed ? "Show chats" : "Hide chats")
    }
}

/// Hides the scroll bar of the ScrollView it sits in. `.scrollIndicators(.never)`
/// isn't enough: with a mouse connected macOS still draws the classic bar and track.
struct NoScroller: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.hide() }
        }
        override func layout() { super.layout(); hide() }
        func hide() {
            guard let scroll = enclosingScrollView else { return }
            if scroll.hasVerticalScroller { scroll.hasVerticalScroller = false }
            if scroll.hasHorizontalScroller { scroll.hasHorizontalScroller = false }
            if scroll.scrollerStyle != .overlay { scroll.scrollerStyle = .overlay }
        }
    }
    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) { view.hide() }
}
