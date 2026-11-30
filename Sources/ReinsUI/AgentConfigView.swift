import AppKit
import PiKit
import SwiftUI
@testable import ReinsCore

/// What the agent is told and what it can use. Each source (Pi's own
/// tools, an MCP server, a skills folder, the extensions folder) is one
/// row with a switch; opening a row lists what's inside, each with its own.
struct AgentConfigView: View {
    @Environment(AppModel.self) private var model
    @ViewState private var expanded: Set<String> = []
    @ViewState private var editingPrompt = false
    @ViewState private var showCommand = false

    var body: some View {
        VStack(spacing: 0) {
            WellHeader(title: "Agent config") { EmptyView() } trailing: {
                IconButton(systemImage: "arrow.clockwise", label: "Ask Pi again", size: 28) {
                    model.loadCapabilities(force: true)
                }
                .opacity(model.capabilities == nil ? 0.4 : 1)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    notice
                    instructions
                    capabilities
                    commandFooter
                }
                .frame(maxWidth: 820, alignment: .leading)
                .padding(.leading, 22)
                .padding(.trailing, 28)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
        }
        .onAppear { model.loadCapabilities() }
    }

    private var agent: Binding<AgentConfig> {
        Binding { model.preferences.agent } set: { model.preferences.agent = $0 }
    }

    // MARK: Sections

    @ViewBuilder private var notice: some View {
        if let chat = model.currentChat, chat.agent != model.preferences.agent, !chat.messages.isEmpty {
            HStack(spacing: 10) {
                Image(systemName: "info.circle").foregroundStyle(Theme.secondary)
                Text("Changes apply to new chats.").font(.system(size: 13))
                Spacer()
                Button { model.newChat() } label: {
                    Label("New chat", systemImage: "plus").font(.system(size: 12.5))
                        .padding(.horizontal, 10).frame(height: 28)
                        .background(Theme.control, in: .rect(cornerRadius: Radius.row, style: .continuous))
                }
                .buttonStyle(PressableStyle())
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(Theme.ink.opacity(0.04), in: .rect(cornerRadius: Radius.control, style: .continuous))
            .padding(.top, 8)
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(title: "Instructions")
            HStack(spacing: 12) {
                SourceTile(kind: .glyph("doc.text"))
                VStack(alignment: .leading, spacing: 1) {
                    Text("System prompt").font(.system(size: 12)).foregroundStyle(Theme.tertiary)
                    Text(model.preferences.agent.systemPrompt.isEmpty ? "None" : model.preferences.agent.systemPrompt)
                        .font(.system(size: 13.5))
                        .lineLimit(2)
                }
                Spacer(minLength: 12)
                TextButton(title: editingPrompt ? "Done" : "Edit", systemImage: editingPrompt ? "checkmark" : "pencil") {
                    withAnimation(.snappy(duration: 0.2)) { editingPrompt.toggle() }
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 56)

            if editingPrompt {
                TextEditor(text: agent.systemPrompt)
                    .font(.system(size: 13.5))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(minHeight: 90)
                    .background(Theme.raised, in: .rect(cornerRadius: Radius.control, style: .continuous))
                    .padding(.leading, 54)
                    .padding(.trailing, 10)
                    .padding(.bottom, 8)
                    .transition(.opacity)
            }

            HStack(spacing: 12) {
                SourceTile(kind: .glyph("text.alignleft"))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Project files").font(.system(size: 12)).foregroundStyle(Theme.tertiary)
                    Text("AGENTS.md and CLAUDE.md in the working folder").font(.system(size: 13.5)).lineLimit(1)
                }
                Spacer(minLength: 12)
                Toggle("Project files", isOn: agent.contextFilesEnabled).toggleStyle(.switch).labelsHidden()
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 56)
        }
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionHeading(title: "Capabilities", detail: summary)
            builtInSource
            if let capabilities = model.capabilities {
                ForEach(capabilities.mcpServers) { server in mcpSource(server) }
                ForEach(capabilities.skillRoots, id: \.self) { root in
                    skillSource(root, skills: capabilities.skills.filter { $0.root == root })
                }
                if !capabilities.extensions.isEmpty { extensionSource(capabilities.extensions) }
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Asking Pi what it can load…").font(.system(size: 13)).foregroundStyle(Theme.secondary)
                }
                .padding(.horizontal, 12)
                .frame(height: 56)
            }
        }
    }

    private var summary: String? {
        guard let capabilities = model.capabilities else { return nil }
        let tools = Capabilities.builtInTools.count + capabilities.mcpServers.reduce(0) { $0 + $1.tools.count }
        let skills = capabilities.skills.filter(\.loads).count
        let sources = 1 + capabilities.mcpServers.count + capabilities.skillRoots.count + (capabilities.extensions.isEmpty ? 0 : 1)
        return "\(sources) sources · \(tools) tools · \(skills) skills"
    }

    private var commandFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { showCommand.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .rotationEffect(.degrees(showCommand ? 90 : 0))
                    Text("Launch command")
                }
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.secondary)
                .contentShape(.rect)
            }
            .buttonStyle(PressableStyle())
            if showCommand {
                Text((["pi", "--mode", "rpc"] + model.preferences.agent.arguments).map(quoted).joined(separator: " "))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.nav)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.code, in: .rect(cornerRadius: Radius.control, style: .continuous))
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 24)
    }

    // MARK: Sources

    private var builtInSource: some View {
        let agent = model.preferences.agent
        let on = !agent.enabledTools.isEmpty
        return SourceRow(
            id: "pi", expanded: $expanded,
            tile: .pi, title: "Built-in tools",
            meta: [.init(icon: "cube", text: "Comes with Pi"), .init(icon: "wrench.adjustable", text: "\(Capabilities.builtInTools.count) tools")],
            hot: agent.enabledTools.contains("bash") || agent.enabledTools.contains("edit") || agent.enabledTools.contains("write"),
            load: on ? .always : nil,
            isOn: Binding {
                on
            } set: { value in
                self.agent.wrappedValue.enabledTools = value ? Set(Capabilities.builtInTools) : []
            }
        ) {
            ForEach(Capabilities.builtInTools, id: \.self) { tool in
                ItemRow(
                    icon: Self.toolIcon(tool), name: tool, detail: Self.toolText[tool] ?? "",
                    tag: Self.toolRisk[tool],
                    isOn: Binding {
                        model.preferences.agent.enabledTools.contains(tool)
                    } set: { value in
                        if value { self.agent.wrappedValue.enabledTools.insert(tool) } else { self.agent.wrappedValue.enabledTools.remove(tool) }
                    }
                )
            }
        }
    }

    private func mcpSource(_ server: Capabilities.MCPServer) -> some View {
        let agent = model.preferences.agent
        let enabled = agent.mcpEnabled && !agent.disabledServers.contains(server.name)
        // The group reads "anything inside is on".
        let on = enabled && (server.tools.isEmpty || server.tools.contains { !agent.disabledMCPTools.contains(server.toolPrefix + $0.name) })
        let direct = server.tools.filter { $0.exposure == "direct" }.count
        var meta: [SourceRow<EmptyView>.Meta] = [.init(icon: "point.3.connected.trianglepath.dotted", text: "MCP server"),
                                                 .init(icon: "wrench.adjustable", text: server.tools.count == 1 ? "1 tool" : "\(server.tools.count) tools")]
        if server.state != "connected" { meta.append(.init(icon: "exclamationmark.triangle", text: server.state.capitalized)) }
        return SourceRow(
            id: "mcp:" + server.name, expanded: $expanded,
            tile: .mcp(server.name), title: Self.displayName(server.name),
            meta: meta.map { .init(icon: $0.icon, text: $0.text) },
            hot: false,
            load: direct > 0 ? .always : .whenNeeded,
            isOn: Binding { on } set: { value in setServer(server.name, value) }
        ) {
            if !server.description.isEmpty {
                Text(server.description)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
            }
            ForEach(server.tools) { tool in
                let full = server.toolPrefix + tool.name
                ItemRow(
                    icon: Self.toolIcon(tool.name), name: tool.name, detail: "",
                    tag: Self.toolRisk[tool.name], load: tool.exposure == "direct" ? .always : .whenNeeded,
                    isOn: Binding {
                        let config = model.preferences.agent
                        return config.mcpEnabled && !config.disabledServers.contains(server.name) && !config.disabledMCPTools.contains(full)
                    } set: { value in setTool(full, of: server, value) }
                )
            }
        }
    }

    private func skillSource(_ root: String, skills: [Capabilities.Skill]) -> some View {
        let every = model.capabilities?.skills.filter(\.loads).map(\.path) ?? []
        let paths = skills.filter(\.loads).map(\.path)
        let selection = model.preferences.agent.skills
        let onCount = paths.filter(selection.includes).count
        let broken = skills.filter { !$0.loads }.count
        var meta: [SourceRow<EmptyView>.Meta] = [.init(icon: "folder", text: Self.tilde(root)),
                                                 .init(icon: "book.closed", text: paths.count == 1 ? "1 skill" : "\(paths.count) skills")]
        if broken > 0 { meta.append(.init(icon: "exclamationmark.triangle", text: "\(broken) not loading")) }
        return SourceRow(
            id: "skills:" + root, expanded: $expanded,
            tile: .skills, title: Self.skillRootName(root),
            meta: meta.map { .init(icon: $0.icon, text: $0.text) },
            hot: false,
            load: onCount > 0 ? .always : nil,
            isOn: Binding { onCount > 0 } set: { value in
                agent.wrappedValue.skills = selection.setting(paths, value, among: every)
            }
        ) {
            ForEach(skills) { skill in
                ItemRow(
                    icon: "book.closed", name: skill.name,
                    detail: skill.loads ? skill.description : "Pi skips this one: its SKILL.md header can't be read.",
                    tag: skill.loads ? nil : "Doesn't load",
                    isOn: Binding {
                        skill.loads && model.preferences.agent.skills.includes(skill.path)
                    } set: { value in
                        agent.wrappedValue.skills = model.preferences.agent.skills.setting(skill.path, value, among: every)
                    }
                )
                .disabled(!skill.loads)
                .opacity(skill.loads ? 1 : 0.6)
            }
        }
    }

    private func extensionSource(_ extensions: [Capabilities.Extension]) -> some View {
        let every = extensions.map(\.path)
        let selection = model.preferences.agent.extensions
        let onCount = every.filter(selection.includes).count
        return SourceRow(
            id: "extensions", expanded: $expanded,
            tile: .extensions, title: "Extensions",
            meta: [.init(icon: "folder", text: "~/.pi/agent/extensions"), .init(icon: "bolt", text: every.count == 1 ? "1 extension" : "\(every.count) extensions")],
            hot: false,
            load: nil,
            isOn: Binding { onCount > 0 } set: { value in
                agent.wrappedValue.extensions = value ? .all : .none
            }
        ) {
            ForEach(extensions) { item in
                ItemRow(
                    icon: "bolt", name: item.name, detail: item.summary,
                    isOn: Binding {
                        model.preferences.agent.extensions.includes(item.path)
                    } set: { value in
                        agent.wrappedValue.extensions = model.preferences.agent.extensions.setting(item.path, value, among: every)
                    }
                )
            }
        }
    }

    /// Turning a server on or off turns all of its tools on or off with it.
    private func setServer(_ name: String, _ on: Bool) {
        var config = model.preferences.agent
        enable(name, on, in: &config)
        if let server = model.capabilities?.mcpServers.first(where: { $0.name == name }) {
            config.disabledMCPTools.subtract(server.tools.map { server.toolPrefix + $0.name })
        }
        model.preferences.agent = config
    }

    /// Turning one tool on also turns its server on, but leaves the server's
    /// other tools as they were (off, if the server was off). Turning the last
    /// one off turns the server off.
    private func setTool(_ full: String, of server: Capabilities.MCPServer, _ on: Bool) {
        var config = model.preferences.agent
        let all = Set(server.tools.map { server.toolPrefix + $0.name })
        let enabled = config.mcpEnabled && !config.disabledServers.contains(server.name)
        if on {
            if !enabled {
                enable(server.name, true, in: &config)
                config.disabledMCPTools.formUnion(all)
            }
            config.disabledMCPTools.remove(full)
        } else {
            config.disabledMCPTools.insert(full)
            if all.isSubset(of: config.disabledMCPTools) {
                enable(server.name, false, in: &config)
                config.disabledMCPTools.subtract(all)
            }
        }
        model.preferences.agent = config
    }

    private func enable(_ name: String, _ on: Bool, in config: inout AgentConfig) {
        let servers = model.capabilities?.mcpServers.map(\.name) ?? []
        if on {
            if !config.mcpEnabled {
                // MCP was off entirely: switch it on for this server only.
                config.disabledServers = Set(servers).subtracting([name])
                config.mcpEnabled = true
            } else {
                config.disabledServers.remove(name)
            }
        } else {
            config.disabledServers.insert(name)
            // With every server off, skip MCP altogether so chats start faster.
            if Set(servers).isSubset(of: config.disabledServers) {
                config.mcpEnabled = false
                config.disabledServers = []
            }
        }
    }

    // MARK: Words and icons

    static let toolText = [
        "read": "Open files in the working folder",
        "edit": "Change files in place",
        "write": "Create new files",
        "bash": "Run shell commands as you",
        "grep": "Search file contents",
        "find": "Find files by name",
        "ls": "List a folder",
    ]
    static let toolRisk = ["bash": "Runs commands", "exec": "Runs commands", "edit": "Changes files", "write": "Changes files"]

    static func toolIcon(_ name: String) -> String {
        switch name {
        case "read": "doc"
        case "edit": "pencil"
        case "write": "doc.badge.plus"
        case "bash", "exec": "apple.terminal"
        case "grep", "memory_search": "magnifyingglass"
        case "find": "doc.text.magnifyingglass"
        case "ls", "browser_profiles": "list.bullet"
        case "repl": "chevron.left.forwardslash.chevron.right"
        default: "wrench.adjustable"
        }
    }

    static func displayName(_ server: String) -> String {
        server.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    static func skillRootName(_ root: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        switch root {
        case home + "/.pi/agent/skills": return "Pi skills"
        case home + "/.agents/skills": return "Agent skills"
        default: return "Skills in " + (root as NSString).lastPathComponent
        }
    }

    static func tilde(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }

    private func quoted(_ argument: String) -> String {
        argument.contains(" ") ? "\"\(argument)\"" : argument
    }
}

// MARK: - Parts

private struct SectionHeading: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 13, weight: .semibold))
            if let detail { Text(detail).font(.system(size: 12)).foregroundStyle(Theme.tertiary) }
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.top, 22)
        .padding(.bottom, 6)
    }
}

private struct TextButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12.5))
                .foregroundStyle(hovered ? Theme.text : Theme.secondary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .hoverFill(hovered)
                .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
    }
}

enum LoadMode { case always, whenNeeded }

/// The square at the start of a source row: a real app icon or logo where
/// there is one, otherwise a coloured glyph.
struct SourceTile: View {
    enum Kind { case pi, mcp(String), skills, extensions, glyph(String) }
    let kind: Kind
    var size: CGFloat = 32

    var body: some View {
        let radius = (size * 0.28).rounded()
        Group {
            switch kind {
            case .pi:
                Text("π")
                    .font(.system(size: size * 0.56, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(hex: 0x141413))
                    .frame(width: size, height: size)
                    .background(Color(hex: 0xECE9E3), in: .rect(cornerRadius: radius, style: .continuous))
            case .mcp(let name):
                Group {
                    if let icon = Self.appIcon(for: name) {
                        Image(nsImage: icon).resizable().interpolation(.high)
                    } else {
                        ProviderLogo(provider: "mcp", size: size * 0.5)
                            .foregroundStyle(Theme.nav)
                            .frame(width: size, height: size)
                            .background(Theme.raised, in: .rect(cornerRadius: radius, style: .continuous))
                    }
                }
                .frame(width: size, height: size)
                .overlay(alignment: .bottomTrailing) {
                    ProviderLogo(provider: "mcp", size: 9)
                        .foregroundStyle(Theme.nav)
                        .frame(width: 15, height: 15)
                        .background(Theme.well, in: .rect(cornerRadius: 4, style: .continuous))
                        .offset(x: 4, y: 4)
                }
            case .skills:
                glyph("book.closed", fg: Color(hex: 0xA9D3AE), bg: Color(hex: 0x2E3A2F), radius: radius)
            case .extensions:
                glyph("bolt", fg: Color(hex: 0xE8C88A), bg: Color(hex: 0x3A3427), radius: radius)
            case .glyph(let name):
                glyph(name, fg: Theme.nav, bg: Theme.raised, radius: radius)
            }
        }
        .accessibilityHidden(true)
    }

    private func glyph(_ name: String, fg: Color, bg: Color, radius: CGFloat) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(fg)
            .frame(width: size, height: size)
            .background(bg, in: .rect(cornerRadius: radius, style: .continuous))
    }

    /// An installed app whose name matches the server's first word, such as
    /// Aside.app for "aside" and "aside-computer".
    @MainActor static func appIcon(for server: String) -> NSImage? {
        if let cached = cache[server] { return cached }
        let word = server.split(separator: "-").first.map(String.init) ?? server
        let candidates = ["/Applications", NSHomeDirectory() + "/Applications"].flatMap { folder in
            [word.capitalized, word, word.uppercased()].map { "\(folder)/\($0).app" }
        }
        let icon = candidates.first(where: FileManager.default.fileExists(atPath:)).map { NSWorkspace.shared.icon(forFile: $0) }
        cache[server] = icon
        return icon
    }
    @MainActor private static var cache: [String: NSImage?] = [:]
}

/// One source: tile, name, what it is, how it loads, and a switch.
/// Clicking the row shows what's inside.
private struct SourceRow<Content: View>: View {
    struct Meta { let icon: String; let text: String }
    let id: String
    @Binding var expanded: Set<String>
    let tile: SourceTile.Kind
    let title: String
    let meta: [Meta]
    let hot: Bool
    let load: LoadMode?
    @Binding var isOn: Bool
    @ViewBuilder var content: () -> Content
    @ViewState private var hovered = false

    init(id: String, expanded: Binding<Set<String>>, tile: SourceTile.Kind, title: String, meta: [Meta], hot: Bool, load: LoadMode?, isOn: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) {
        self.id = id
        _expanded = expanded
        self.tile = tile
        self.title = title
        self.meta = meta
        self.hot = hot
        self.load = load
        _isOn = isOn
        self.content = content
    }

    var body: some View {
        let open = expanded.contains(id)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.tertiary)
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .frame(width: 10)
                SourceTile(kind: tile)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(title).font(.system(size: 13.5, weight: .medium))
                        if hot {
                            Circle().fill(Theme.danger).frame(width: 6, height: 6)
                                .help("Can change files or run commands")
                        }
                    }
                    HStack(spacing: 12) {
                        ForEach(meta, id: \.text) { item in
                            Label(item.text, systemImage: item.icon)
                                .labelStyle(MetaLabelStyle())
                        }
                    }
                }
                Spacer(minLength: 12)
                if let load { LoadBadge(mode: load) }
                Toggle(title, isOn: $isOn).toggleStyle(.switch).labelsHidden()
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 60)
            .contentShape(.rect)
            .onTapGesture {
                withAnimation(.snappy(duration: 0.22)) {
                    if open { expanded.remove(id) } else { expanded.insert(id) }
                }
            }
            .background(open || hovered ? Theme.ink.opacity(open ? 0.035 : 0.025) : .clear, in: .rect(cornerRadius: Radius.control, style: .continuous))
            .onHover { hovered = $0 }

            if open {
                VStack(alignment: .leading, spacing: 0) { content() }
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) { Theme.ink.opacity(0.07).frame(width: 1) }
                    .padding(.leading, 64)
                    .padding(.trailing, 10)
                    .padding(.vertical, 4)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

private struct MetaLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.font(.system(size: 10))
            configuration.title
        }
        .font(.system(size: 12))
        .foregroundStyle(Theme.meta)
        .lineLimit(1)
    }
}

/// A pin for "sent with every message", a clock for "loaded when needed".
/// How a tool reaches the model. "Always loaded" tools are described to the
/// model in every message, which costs context each turn but means it can
/// use them straight away. "On demand" tools stay out of the prompt until
/// the agent searches for them. A label, not a button.
private struct LoadBadge: View {
    let mode: LoadMode
    var compact = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: mode == .always ? "bolt.fill" : "magnifyingglass")
                .font(.system(size: compact ? 9 : 10, weight: .semibold))
            Text(mode == .always ? "Always loaded" : "On demand")
                .font(.system(size: compact ? 11 : 11.5))
        }
        .foregroundStyle(mode == .always ? Theme.secondary : Theme.tertiary)
        .fixedSize()
        .help(mode == .always
            ? "Described to the model in every message, so it can use this straight away. Costs a little context each turn."
            : "Kept out of the prompt until the agent looks for it, so it costs nothing until used.")
    }
}

/// One thing inside a source: a tool, a skill or an extension.
private struct ItemRow: View {
    let icon: String
    let name: String
    let detail: String
    var tag: String?
    var load: LoadMode?
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.tertiary)
                .frame(width: 16)
            Text(name)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(isOn ? Theme.text : Theme.secondary)
                .lineLimit(1)
                .layoutPriority(1)
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(1)
                    .help(detail)
            }
            if let tag {
                Text(tag)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.danger)
                    .padding(.horizontal, 7)
                    .frame(height: 20)
                    .background(Theme.danger.opacity(0.1), in: .rect(cornerRadius: Radius.mark, style: .continuous))
                    .fixedSize()
            }
            Spacer(minLength: 8)
            if let load { LoadBadge(mode: load, compact: true) }
            Toggle(name, isOn: $isOn).toggleStyle(.switch).labelsHidden().controlSize(.mini)
        }
        .padding(.horizontal, 8)
        .frame(height: 36)
        .hoverHighlight()
        .padding(.horizontal, -8)
    }
}
