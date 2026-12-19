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
    /// The provider row that's open for connecting or signing out.
    @ViewState private var openRow: String?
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
                    isConnected: provider.ids.contains(where: connected.contains),
                    modelCount: provider.ids.reduce(0) { $0 + (HarnessCatalog.pi.countsByProvider[$1] ?? 0) },
                    isOpen: Binding(
                        get: { openRow == provider.id },
                        set: { open in withAnimation(.snappy(duration: 0.2)) { openRow = open ? provider.id : nil } }
                    ),
                    executablePath: model.preferences.executablePath,
                    saveKey: { key in
                        try ProviderAccounts.connect(provider.id, apiKey: key)
                        if provider.id == NousResearch.provider {
                            // Ask Nous which Hermes models this key can use, then register them.
                            Task {
                                do {
                                    try await NousResearch.connect(keychainCommand: ProviderAccounts.keychainCommand(provider.id), apiKey: key)
                                    refresh()
                                } catch {
                                    try? ProviderAccounts.disconnect(provider.id)
                                    self.error = error.localizedDescription
                                    connected = ProviderAccounts.connected()
                                }
                            }
                        } else {
                            if provider.id == "openrouter" { Task { if await NousResearch.addOpenRouterHermes(force: true) { model.reloadAgent() } } }
                            refresh()
                        }
                    },
                    signedIn: {
                        if provider.id == "openrouter" { Task { if await NousResearch.addOpenRouterHermes(force: true) { model.reloadAgent() } } }
                        refresh()
                    },
                    signOut: {
                        do {
                            for id in provider.ids where connected.contains(id) { try ProviderAccounts.disconnect(id) }
                            if provider.id == NousResearch.provider { NousResearch.disconnect(); NousPortal.signOut() }
                            refresh()
                        } catch {
                            self.error = error.localizedDescription
                        }
                    }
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
    }

    private func refresh() {
        connected = ProviderAccounts.connected()
        model.reloadAgent()
        error = nil
        withAnimation(.snappy(duration: 0.2)) { openRow = nil }
    }

    /// Connected providers first, then the rest Pi supports.
    private var providers: [Provider] {
        let known = Provider.known
        let extra = connected.subtracting(known.flatMap(\.ids)).sorted().map(Provider.named)
        let all = known + extra
        return all.filter { $0.ids.contains(where: connected.contains) } + all.filter { !$0.ids.contains(where: connected.contains) }
    }

    private var defaultModelButton: some View {
        let models = model.availableModels
        let current = HarnessCatalog.pi.model(id: model.preferences.agent.defaultModel)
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

/// A provider, connected or not. Connecting and signing out both happen in
/// the row itself: an API key field, or a sign-in code for account-based
/// providers. No sheets, no dialogs.
private struct ProviderRow: View {
    let provider: Provider
    let isConnected: Bool
    let modelCount: Int
    @Binding var isOpen: Bool
    let executablePath: String
    let saveKey: (String) throws -> Void
    let signedIn: () -> Void
    let signOut: () -> Void
    @ViewState private var hovered = false
    @ViewState private var key = ""
    @ViewState private var keyError: String?
    @ViewState private var signIn: AccountSignIn?
    /// For providers with an account sign-in, the key field stays tucked away.
    @ViewState private var showKey = false
    @FocusState private var keyFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isOpen {
                Group {
                    if isConnected { signOutConfirm } else { connectForm }
                }
                .padding(.leading, 52)
                .padding(.trailing, 10)
                .padding(.bottom, 14)
                .transition(.opacity)
            }
        }
        .background(isOpen ? Theme.ink.opacity(0.035) : hovered ? Theme.hover : .clear, in: .rect(cornerRadius: Radius.control, style: .continuous))
        .onHover { hovered = $0 }
        .onChange(of: isOpen) { _, open in
            if !open { cancel() }
        }
        .onChange(of: signIn?.state) { _, state in
            if state == .finished { signIn = nil; signedIn() }
        }
    }

    private var header: some View {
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
                if !isOpen {
                    pill("Sign out", icon: "rectangle.portrait.and.arrow.right", primary: false) { isOpen = true }
                }
            } else if !isOpen {
                pill("Connect", icon: "link", primary: true) {
                    isOpen = true
                    keyFocused = provider.takesAPIKey && provider.account == nil
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 56)
    }

    @ViewBuilder private var connectForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let account = provider.account {
                signInSection(account)
            }
            if provider.takesAPIKey, signIn == nil {
                if provider.account != nil && !showKey {
                    Button { withAnimation(.snappy(duration: 0.18)) { showKey = true; keyFocused = true } } label: {
                        Text("or use an API key").font(.system(size: 12)).foregroundStyle(Theme.tertiary).underline()
                    }
                    .buttonStyle(PressableStyle())
                }
                if provider.account == nil || showKey {
                    HStack(spacing: 8) {
                        Image(systemName: "key").font(.system(size: 12)).foregroundStyle(Theme.tertiary)
                        SecureField("Paste your \(provider.name) API key", text: $key)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .focused($keyFocused)
                            .onSubmit(save)
                        pill("Connect", icon: nil, primary: true, action: save)
                            .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 4)
                    .frame(height: 38)
                    .background(Theme.raised, in: .rect(cornerRadius: Radius.control, style: .continuous))
                    Text(keyError ?? "Kept in your login keychain.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(keyError == nil ? Theme.tertiary : Theme.danger)
                }
            }
            Button("Cancel") { isOpen = false }
                .buttonStyle(PressableStyle())
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
        }
    }

    @ViewBuilder private func signInSection(_ account: String) -> some View {
        switch signIn?.state {
        case nil:
            pill("Sign in with \(account)", icon: "person.crop.circle", primary: true) {
                let session = AccountSignIn(provider: provider.accountProvider ?? provider.id)
                signIn = session
                session.start(executablePath: executablePath)
            }
        case .starting:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Starting sign-in…").font(.system(size: 12.5)).foregroundStyle(Theme.secondary)
            }
        case .waiting(let page, let code) where code.isEmpty:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Continue signing in in your browser…").font(.system(size: 12.5)).foregroundStyle(Theme.secondary)
                }
                pill("Open page again", icon: "arrow.up.right.square", primary: false) { NSWorkspace.shared.open(page) }
            }
        case .waiting(let page, let code):
            VStack(alignment: .leading, spacing: 10) {
                Text("Your browser opened \(page.host() ?? "the sign-in page"). Paste this code there (it's copied):")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.secondary)
                HStack(spacing: 10) {
                    Text(code)
                        .font(.system(size: 22, weight: .semibold, design: .monospaced))
                        .textSelection(.enabled)
                    pill("Copy", icon: "doc.on.doc", primary: false) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(code, forType: .string)
                    }
                    pill("Open again", icon: "arrow.up.right.square", primary: false) {
                        NSWorkspace.shared.open(page)
                    }
                }
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Waiting for you to finish in the browser…").font(.system(size: 12)).foregroundStyle(Theme.tertiary)
                }
            }
        case .finished:
            Label("Signed in", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.success)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Label(message, systemImage: "exclamationmark.triangle").font(.system(size: 12.5)).foregroundStyle(Theme.danger)
                pill("Try again", icon: "arrow.clockwise", primary: false) { signIn = nil }
            }
        }
    }

    private var signOutConfirm: some View {
        HStack(spacing: 10) {
            Text("Sign out of \(provider.name)? Open chats keep working until you close them.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 8)
            Button("Cancel") { isOpen = false }
                .buttonStyle(PressableStyle())
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
            Button(action: signOut) {
                Text("Sign out")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.window)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Theme.danger, in: .rect(cornerRadius: Radius.row, style: .continuous))
            }
            .buttonStyle(PressableStyle())
        }
    }

    private func pill(_ title: String, icon: String?, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 11, weight: .semibold)) }
                Text(title)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(primary ? Theme.window : Theme.nav)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(primary ? Theme.text : Theme.control, in: .rect(cornerRadius: Radius.row, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }

    private func save() {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            try saveKey(trimmed)
            key = ""
            keyError = nil
        } catch {
            keyError = error.localizedDescription
        }
    }

    private func cancel() {
        signIn?.cancel()
        signIn = nil
        showKey = false
        key = ""
        keyError = nil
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
        case .needsRestart: "App code changed: updating shortly"
        case .restarting: "Building the update…"
        case .waitingForReply: "Update ready, applies after the current reply"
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
        ("Show or hide the side panel", ["⌘", "\\"]),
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
