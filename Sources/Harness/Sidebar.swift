import PiKit
import SwiftUI

/// Sidebar on the window background, then one or two rounded wells:
/// the chat (or Agent Config) and, when open, the browser.
struct ContentView: View {
    @Environment(AppModel.self) private var model
    @ViewState private var dragStart: CGFloat?

    var body: some View {
        HStack(spacing: 0) {
            if model.sidebarVisible {
                Sidebar()
                    .frame(width: 236)
                    .transition(.move(edge: .leading).combined(with: .opacity))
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
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.well, in: .rect(cornerRadius: Radius.well, style: .continuous))

                if model.panelOpen {
                    resizeHandle
                    BrowserWell()
                        .frame(width: model.panelWidth)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(8)
            .padding(.leading, model.sidebarVisible ? -8 : 0)
        }
        .foregroundStyle(Theme.text)
        .background(Theme.window)
        .ignoresSafeArea()
    }

    /// The gap between the wells doubles as the resize handle.
    private var resizeHandle: some View {
        Capsule()
            .fill(Color.white.opacity(dragStart == nil ? 0.10 : 0.25))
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
                IconButton(systemImage: "sidebar.left", label: "Hide sidebar (⌃S)", size: 28) {
                    model.toggleSidebar()
                }
            }
            .frame(height: 28)
            .padding(.top, 3)

            VStack(spacing: 1) {
                SidebarItem(icon: "plus", title: "New chat", shortcut: "⌘N") { model.newChat() }
                if model.isSearching {
                    searchField
                } else {
                    SidebarItem(icon: "magnifyingglass", title: "Search", shortcut: "⌘K") { model.startSearch() }
                }
                SidebarItem(icon: "globe", title: "Browser", shortcut: "⌘\\", isSelected: model.panelOpen) {
                    model.togglePanel()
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
                    ForEach(visibleChats) { chat in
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
                    }
                }
            }
            .scrollIndicators(.never)

            VStack(spacing: 1) {
                SidebarItem(icon: "slider.horizontal.3", title: "Agent config", isSelected: model.route == .agentConfig) {
                    model.route = .agentConfig
                }
                SettingsLink {
                    SidebarItemLabel(icon: "gearshape", title: "Settings", shortcut: "⌘,", isSelected: false)
                }
                .buttonStyle(.plain)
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
            .buttonStyle(.plain)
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
        .buttonStyle(.plain)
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
                .foregroundStyle(isSelected ? .white : Color(hex: 0xCFCBC4))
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
