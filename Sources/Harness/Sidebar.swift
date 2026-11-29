import PiKit
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        NavigationSplitView(columnVisibility: $model.sidebarVisibility) {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 380)
        } detail: {
            switch model.route {
            case .chat(let id):
                if let chat = model.chats.first(where: { $0.id == id }) {
                    ChatView(chat: chat)
                        .id(chat.id)
                }
            case .agentConfig:
                AgentConfigView()
            }
        }
        .onAppear { model.preferences.applyAppearance() }
    }
}

private struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @ViewState private var renaming: ChatSession?
    @ViewState private var renameText = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var model = model

        VStack(spacing: 0) {
            VStack(spacing: 2) {
                Button {
                    model.newChat()
                } label: {
                    SidebarLabel(icon: "plus", title: "New")
                }
                if model.isSearching {
                    searchField
                } else {
                    Button {
                        model.startSearch()
                    } label: {
                        SidebarLabel(icon: "magnifyingglass", title: "Search")
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.isSearching && !model.searchText.isEmpty ? "Results" : "Chats")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.top, 18)
                        .padding(.bottom, 4)

                    ForEach(visibleChats) { chat in
                        chatRow(chat)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }

            VStack(spacing: 2) {
                Button {
                    model.route = .agentConfig
                } label: {
                    SidebarLabel(icon: "slider.horizontal.3", title: "Agent Config", isSelected: model.route == .agentConfig)
                }
                SettingsLink {
                    SidebarLabel(icon: "gearshape", title: "Settings")
                }
            }
            .padding(10)
        }
        .buttonStyle(.plain)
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
        return HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .frame(width: 20)
                .foregroundStyle(.secondary)
            TextField("Search chats", text: $model.searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onExitCommand(perform: endSearch)
            Button(action: endSearch) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 9))
        .onAppear { searchFocused = true }
    }

    private func endSearch() {
        model.isSearching = false
        model.searchText = ""
    }

    private func chatRow(_ chat: ChatSession) -> some View {
        SidebarLabel(title: chat.title, isSelected: model.route == .chat(chat.id)) { hovered in
            if chat.isRunning {
                ProgressView()
                    .controlSize(.mini)
            } else if hovered || model.route == .chat(chat.id) {
                Menu {
                    Button("Rename…") {
                        renameText = chat.title
                        renaming = chat
                    }
                    Button("Close Chat") { model.close(chat) }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 22, height: 22)
                        .contentShape(.rect)
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .fixedSize()
            }
        }
        .onTapGesture { model.route = .chat(chat.id) }
    }

    private var renameBinding: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
    }
}

/// One sidebar row: optional icon, title, hover and selection highlight.
private struct SidebarLabel<Trailing: View>: View {
    var icon: String?
    var title: String
    var isSelected = false
    @ViewBuilder var trailing: (_ hovered: Bool) -> Trailing
    @ViewState private var hovered = false

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .frame(width: 20)
            }
            Text(title)
                .lineLimit(1)
            Spacer(minLength: 0)
            trailing(hovered)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(highlight, in: .rect(cornerRadius: 9))
        .contentShape(.rect)
        .onHover { hovered = $0 }
    }

    private var highlight: AnyShapeStyle {
        if isSelected { return AnyShapeStyle(.quaternary) }
        if hovered { return AnyShapeStyle(.quaternary.opacity(0.5)) }
        return AnyShapeStyle(.clear)
    }
}

extension SidebarLabel where Trailing == EmptyView {
    init(icon: String? = nil, title: String, isSelected: Bool = false) {
        self.init(icon: icon, title: title, isSelected: isSelected) { _ in EmptyView() }
    }
}
