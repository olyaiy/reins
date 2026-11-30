import AppKit
import PiKit
import SwiftUI
@testable import ReinsCore

/// Settings, inside the well like every other page.
struct SettingsPage: View {
    enum Section: String, CaseIterable, Identifiable {
        case models = "Models"
        case general = "General"
        case shortcuts = "Shortcuts"
        var id: Self { self }
        var icon: String {
            switch self {
            case .models: "cube"
            case .general: "gearshape"
            case .shortcuts: "keyboard"
            }
        }
    }

    @Environment(AppModel.self) private var model
    @ViewState private var section = Section.models

    var body: some View {
        VStack(spacing: 0) {
            WellHeader(title: "Settings") { EmptyView() } trailing: { EmptyView() }
            HStack(alignment: .top, spacing: 36) {
                VStack(spacing: 1) {
                    ForEach(Section.allCases) { item in
                        SettingsNavRow(section: item, isSelected: item == section) { section = item }
                    }
                }
                .frame(width: 190)
                .padding(.top, 6)

                ScrollView {
                    Group {
                        switch section {
                        case .models: ModelsSettings()
                        case .general: GeneralSettings()
                        case .shortcuts: ShortcutsSettings()
                        }
                    }
                    .frame(maxWidth: 640, alignment: .leading)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.never)
            }
            .padding(.leading, 12)
            .padding(.trailing, 32)
        }
    }
}

private struct SettingsNavRow: View {
    let section: SettingsPage.Section
    let isSelected: Bool
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: section.icon)
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? Theme.text : Theme.secondary)
                    .frame(width: 18)
                Text(section.rawValue)
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? Theme.text : Theme.nav)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(isSelected ? Theme.selected : hovered ? Theme.hover : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Theme.tertiary)
            .padding(.leading, 10)
            .padding(.top, 22)
            .padding(.bottom, 6)
    }
}

/// Title and subtitle on the left, a control on the right.
struct SettingRow<Control: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var control: () -> Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13.5)).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(Theme.tertiary).lineLimit(2)
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 12)
            control()
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 52)
    }
}

// MARK: Models

private struct ModelsSettings: View {
    @Environment(AppModel.self) private var model
    @ViewState private var connected = ProviderAccounts.connected()
    @ViewState private var connecting: Provider?
    @ViewState private var signingOut: Provider?
    @ViewState private var pickerOpen = false
    @ViewState private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: "New chats").padding(.top, -16)
            SettingRow(title: "Model", subtitle: "Picking a model in a chat also updates this") {
                defaultModelButton
            }
            SettingRow(title: "Thinking", subtitle: "Used when the model supports it") {
                ThinkingSlider(
                    levels: ["off", "low", "medium", "high", "max"],
                    selected: model.preferences.agent.thinking.isEmpty ? "high" : model.preferences.agent.thinking
                ) { model.preferences.agent.thinking = $0 }
            }

            SectionTitle(text: "Providers")
            ForEach(providers) { provider in
                ProviderRow(
                    provider: provider,
                    isConnected: connected.contains(provider.id),
                    modelCount: model.availableModels.filter { $0.provider == provider.id }.count,
                    connect: { connecting = provider },
                    signOut: { signingOut = provider }
                )
            }
            if let error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.danger)
                    .padding(10)
            }
            Text("Keys you add here are stored in your login keychain. Pi reads them when a chat starts, so new providers appear in new chats.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.tertiary)
                .padding(.horizontal, 10)
                .padding(.top, 10)
        }
        .sheet(item: $connecting) { provider in
            ConnectSheet(provider: provider) { key in
                do {
                    try ProviderAccounts.connect(provider.id, apiKey: key)
                    connected = ProviderAccounts.connected()
                    model.reloadAgent()
                    error = nil
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
        .confirmationDialog(
            "Sign out of \(signingOut?.name ?? "")?",
            isPresented: Binding(get: { signingOut != nil }, set: { if !$0 { signingOut = nil } }),
            presenting: signingOut
        ) { provider in
            Button("Sign Out", role: .destructive) {
                do {
                    try ProviderAccounts.disconnect(provider.id)
                    connected = ProviderAccounts.connected()
                    model.reloadAgent()
                } catch {
                    self.error = error.localizedDescription
                }
            }
        } message: { _ in
            Text("Pi removes the stored credential. Chats already open keep working until you close them.")
        }
    }

    /// Connected providers first, then the rest Pi supports.
    private var providers: [Provider] {
        let known = Provider.known
        let extra = connected.subtracting(known.map(\.id)).sorted().map(Provider.named)
        let all = known + extra
        return all.filter { connected.contains($0.id) } + all.filter { !connected.contains($0.id) }
    }

    private var defaultModelButton: some View {
        let models = model.availableModels
        let current = models.first { $0.id == model.preferences.agent.defaultModel }
            ?? model.currentChat?.model
        return Button {
            pickerOpen.toggle()
        } label: {
            HStack(spacing: 7) {
                if let current {
                    ProviderMark(provider: current.provider)
                    Text(ModelPanel.shortName(current))
                } else {
                    Text("Pi's default")
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.tertiary)
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(Theme.raised, in: .rect(cornerRadius: Radius.control, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .overlay(alignment: .topTrailing) {
            if pickerOpen {
                ModelPanel(models: models, current: current, pickModel: { picked in
                    model.preferences.agent.defaultModel = picked.id
                }, favourites: model.preferences.favouriteModels,
                   toggleFavourite: { model.preferences.toggleFavourite($0.id) },
                   close: { pickerOpen = false })
                .offset(y: 40)
                .zIndex(1)
            }
        }
        .zIndex(1)
    }
}

private struct ProviderRow: View {
    let provider: Provider
    let isConnected: Bool
    let modelCount: Int
    let connect: () -> Void
    let signOut: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        HStack(spacing: 12) {
            ProviderMark(provider: provider.id, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(provider.name).font(.system(size: 13.5)).lineLimit(1)
                Text(isConnected && modelCount > 0 ? "\(modelCount) models" : provider.blurb)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(1)
            }
            .layoutPriority(1)
            Spacer(minLength: 12)
            if isConnected {
                HStack(spacing: 6) {
                    Circle().fill(Theme.success).frame(width: 6, height: 6)
                    Text("Connected")
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.success)
                Menu {
                    Button(role: .destructive, action: signOut) {
                        Label("Sign Out…", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                    .menuIcons()
                } label: {
                    Text("Manage")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.nav)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Theme.control, in: .rect(cornerRadius: Radius.row, style: .continuous))
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
            } else {
                Button(action: connect) {
                    Text("Connect")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.window)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Theme.text, in: .rect(cornerRadius: Radius.row, style: .continuous))
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 56)
        .hoverFill(hovered)
        .onHover { hovered = $0 }
    }
}

private struct ConnectSheet: View {
    let provider: Provider
    let save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @ViewState private var key = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ProviderMark(provider: provider.id, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect \(provider.name)").font(.system(size: 15, weight: .semibold))
                    Text("Paste an API key from your \(provider.name) account.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.secondary)
                }
            }
            SecureField("API key", text: $key)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5, design: .monospaced))
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Theme.raised, in: .rect(cornerRadius: Radius.control, style: .continuous))
                .onSubmit(submit)
            Text("Stored in your login keychain. Only Pi reads it, when a chat starts.")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.tertiary)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Connect", action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 420)
        .background(Theme.panel)
    }

    private func submit() {
        guard !key.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        save(key)
        dismiss()
    }
}

struct ThinkingSegments: View {
    let levels: [String]
    let selected: String
    let pick: (String) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(levels, id: \.self) { level in
                let isOn = level == selected
                Button { pick(level) } label: {
                    Text(level == "xhigh" ? "X-High" : level.capitalized)
                        .font(.system(size: 12, weight: isOn ? .semibold : .regular))
                        .foregroundStyle(isOn ? Theme.text : Theme.tertiary)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(isOn ? Theme.controlHover : .clear, in: .rect(cornerRadius: 6, style: .continuous))
                        .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
    }
}

// MARK: General

private struct GeneralSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var preferences = model.preferences

        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: "Agent").padding(.top, -16)
            SettingRow(title: "Pi executable", subtitle: PiProcess.locate()?.path ?? "Not found") {
                TextField("Find automatically", text: $preferences.executablePath)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .padding(.horizontal, 10)
                    .frame(width: 240, height: 30)
                    .background(Theme.raised, in: .rect(cornerRadius: Radius.row, style: .continuous))
            }
            SettingRow(
                title: "Working folder",
                subtitle: preferences.workingDirectory.isEmpty ? "Your home folder" : preferences.workingDirectory
            ) {
                Button("Choose…", action: chooseFolder)
                    .buttonStyle(PressableStyle())
                    .font(.system(size: 12.5, weight: .medium))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Theme.control, in: .rect(cornerRadius: Radius.row, style: .continuous))
            }
            Text("Both apply to new chats.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.tertiary)
                .padding(.horizontal, 10)

            if LiveReload.isAvailable {
                DeveloperSettings()
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url {
            model.preferences.workingDirectory = url.path
        }
    }
}

// MARK: Developer

/// Live reload: Reins rebuilds its own screens when their source changes,
/// and restyles from the design values file without compiling.
private struct DeveloperSettings: View {
    private var live = LiveReload.shared
    @ViewState private var enabled = UserDefaults.standard.object(forKey: "liveReload") as? Bool ?? true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: "Developer")
            SettingRow(title: "Live reload", subtitle: "Rebuild screens and apply design values as their files are saved") {
                Toggle("Live reload", isOn: $enabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .onChange(of: enabled) { _, on in
                        UserDefaults.standard.set(on, forKey: "liveReload")
                        if on { live.startWatching() } else { live.stopWatching() }
                    }
            }
            SettingRow(title: "Source", subtitle: LiveReload.sourceRoot.map { Self.tilde($0.path) } ?? "") {
                HStack(spacing: 8) {
                    action("Design values", "slider.horizontal.below.square.and.square.filled") {
                        if let url = DesignValues.fileURL { NSWorkspace.shared.open(url) }
                    }
                    action("Reload now", "arrow.clockwise") { live.reloadNow() }
                }
            }
            SettingRow(title: "Last build", subtitle: lastBuild) { EmptyView() }
        }
    }

    private var lastBuild: String {
        switch live.status {
        case .idle: live.isActive ? "Watching for changes" : "Off"
        case .building: "Building…"
        case .reloaded(let seconds): String(format: "Reloaded in %.1f s", seconds)
        case .failed(let message, let file): (file.map { "\($0): " } ?? "") + message
        case .needsRestart: "App code changed: restart to apply"
        case .restarting: "Rebuilding the app…"
        }
    }

    private func action(_ title: String, _ icon: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon)
                .font(.system(size: 12.5, weight: .medium))
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Theme.control, in: .rect(cornerRadius: Radius.row, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }

    private static func tilde(_ path: String) -> String {
        let home = NSHomeDirectory()
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }
}

// MARK: Shortcuts

private struct ShortcutsSettings: View {
    private let shortcuts: [(String, [String])] = [
        ("New chat", ["⌘", "N"]),
        ("Show or hide the sidebar", ["⌘", "S"]),
        ("Show or hide the browser", ["⌘", "\\"]),
        ("Search chats", ["⌘", "K"]),
        ("Stop the reply", ["⌘", "."]),
        ("Settings", ["⌘", ","]),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: "Keyboard").padding(.top, -16)
            ForEach(shortcuts, id: \.0) { title, keys in
                HStack {
                    Text(title).font(.system(size: 13.5))
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(keys, id: \.self) { key in
                            Text(key)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.nav)
                                .frame(minWidth: 22, minHeight: 22)
                                .padding(.horizontal, 3)
                                .background(Theme.raised, in: .rect(cornerRadius: 6, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 40)
            }
        }
    }
}
