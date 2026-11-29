import AppKit
import PiKit
import SwiftUI

/// Everything that goes into the harness: what the app is set to send, what
/// is installed on disk, and what the current chat really sent.
struct AgentConfigView: View {
    @Environment(AppModel.self) private var model
    @ViewState private var skills: [InstalledResource] = []
    @ViewState private var extensions: [InstalledResource] = []
    @ViewState private var mcpServers: [InstalledResource] = []
    @ViewState private var sent: SentPayload?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Agent config")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            .padding(.leading, model.sidebarVisible ? 26 : 84)
            .frame(height: 50)
            form
        }
    }

    private var form: some View {
        @Bindable var preferences = model.preferences

        return Form {
            if let chat = model.currentChat, chat.agent != preferences.agent {
                Section {
                    HStack {
                        Label("Changes apply to new chats. Open chats keep the configuration they started with.", systemImage: "info.circle")
                        Spacer()
                        Button("New Chat") { model.newChat() }
                    }
                }
            }

            Section("System Prompt") {
                TextEditor(text: $preferences.agent.systemPrompt)
                    .font(.body.monospaced())
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 70)
            }

            Section {
                ForEach(AgentConfig.builtInTools, id: \.self) { tool in
                    Toggle(tool, isOn: toolBinding(tool))
                }
            } header: {
                Text("Tools")
            } footer: {
                Text("Off by default. With no tools the model can only reply with text.")
            }

            Section("Model") {
                Picker("Default model", selection: $preferences.agent.defaultModel) {
                    Text("Harness default").tag("")
                    ForEach(model.availableModels) { option in
                        Text("\(option.name) (\(option.provider))").tag(option.id)
                    }
                }
            }

            Section {
                Toggle("Load skills", isOn: $preferences.agent.skillsEnabled)
                resourceRows(skills, empty: "No skills installed")
            } header: {
                Text("Skills")
            }

            Section {
                Toggle("Load extensions", isOn: $preferences.agent.extensionsEnabled)
                resourceRows(extensions, empty: "No extensions installed")
            } header: {
                Text("Extensions")
            }

            Section {
                Toggle("Connect MCP servers", isOn: $preferences.agent.mcpEnabled)
                resourceRows(mcpServers, empty: "No MCP servers configured")
            } header: {
                Text("MCP Servers")
            } footer: {
                Text("MCP support is itself an extension, so it also needs extensions loaded.")
            }

            Section("Context Files") {
                Toggle("Load AGENTS.md and CLAUDE.md", isOn: $preferences.agent.contextFilesEnabled)
            }

            Section {
                Text((["pi", "--mode", "rpc"] + preferences.agent.arguments).map(quoted).joined(separator: " "))
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
            } header: {
                Text("Launch Command")
            } footer: {
                Text("The exact command a new chat starts with.")
            }

            sentSection
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .task {
            skills = HarnessInstall.skills()
            extensions = HarnessInstall.extensions()
            mcpServers = HarnessInstall.mcpServers()
        }
        .task(id: model.currentChat?.sessionFile) {
            sent = model.currentChat?.sessionFile.flatMap(SentPayload.read(sessionFile:))
        }
    }

    @ViewBuilder private var sentSection: some View {
        Section {
            if let sent {
                LabeledContent("Tools declared", value: sent.tools.isEmpty ? "None" : sent.tools.joined(separator: ", "))
                ForEach(sent.sections, id: \.name) { section in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(section.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(section.text)
                            .font(.callout.monospaced())
                            .textSelection(.enabled)
                    }
                }
            } else {
                Text("Nothing sent yet. This fills in after the first message of the current chat.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Sent in the Current Chat")
        } footer: {
            Text("Read back from the chat's session file: the prompt and tools the model actually received.")
        }
    }

    @ViewBuilder private func resourceRows(_ resources: [InstalledResource], empty: String) -> some View {
        if resources.isEmpty {
            Text(empty)
                .foregroundStyle(.secondary)
        }
        ForEach(resources) { resource in
            VStack(alignment: .leading, spacing: 2) {
                Text(resource.name)
                if !resource.detail.isEmpty {
                    Text(resource.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
    }

    private func toolBinding(_ tool: String) -> Binding<Bool> {
        Binding {
            model.preferences.agent.enabledTools.contains(tool)
        } set: { enabled in
            if enabled {
                model.preferences.agent.enabledTools.insert(tool)
            } else {
                model.preferences.agent.enabledTools.remove(tool)
            }
        }
    }

    private func quoted(_ argument: String) -> String {
        argument.contains(" ") ? "\"\(argument)\"" : argument
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var preferences = model.preferences

        Form {
            Section {
                TextField(
                    "Agent executable",
                    text: $preferences.executablePath,
                    prompt: Text(PiProcess.locate()?.path ?? "Not found")
                )
                LabeledContent("Working folder") {
                    HStack {
                        Text(preferences.workingDirectory.isEmpty ? "Home folder" : preferences.workingDirectory)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.head)
                        Button("Choose…", action: chooseFolder)
                    }
                }
            } footer: {
                Text("Leave the executable empty to find it automatically. Both apply to new chats.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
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
