import AppKit
import PiKit
import SwiftUI
@testable import ReinsCore

/// A reply that couldn't be written, said in plain words where the reply
/// would have been, with the way forward under it: send the message again
/// with another model (the one used before this one, or any other from the
/// menu), the fix for the account, and the provider's own words on request.
struct FailureRow: View {
    @Environment(AppModel.self) private var app
    let message: ChatMessage
    let chat: ChatSession
    /// Only the newest failure offers to send again; older ones just say what happened.
    let isLatest: Bool
    @ViewState private var showDetails = false

    private var kind: RunFailure { RunFailure(message.text) }

    /// The failed model as the catalog knows it, for its proper name.
    private var failed: PiModel? {
        guard let failed = message.failedModel else { return nil }
        return chat.availableModels.first { $0.id == failed.id } ?? failed
    }
    private var modelName: String { failed.map(ModelPanel.shortName) ?? "the model" }
    private var providerName: String { failed.map { Provider.named($0.provider).name } ?? "The provider" }

    private var sentence: String {
        switch kind {
        case .credits: "\(providerName) is out of credits, so \(modelName) couldn't answer."
        case .busy: "\(providerName) is busy right now, so \(modelName) couldn't answer."
        case .signIn: "Reins can't sign in to \(providerName), so \(modelName) couldn't answer."
        case .tooLong: "This chat has grown too long for \(modelName) to read in one go."
        case .offline: "Reins couldn't reach \(providerName). Check your internet connection."
        case .modelGone: "\(modelName) isn't offered by \(providerName) anymore."
        case .other: "Something went wrong with \(providerName), so \(modelName) couldn't answer."
        }
    }

    private var glyph: String {
        switch kind {
        case .credits: "creditcard"
        case .busy: "hourglass"
        case .signIn: "key"
        case .tooLong: "text.line.last.and.arrowtriangle.forward"
        case .offline: "wifi.slash"
        case .modelGone: "nosign"
        case .other: "exclamationmark.triangle"
        }
    }

    /// Amber for what needs money or a sign-in; quiet for the rest.
    private var glyphColour: Color {
        kind == .credits || kind == .signIn ? Color(red: 0.85, green: 0.65, blue: 0.36) : Theme.secondary
    }

    // MARK: Which model to send with

    private func available(_ id: String) -> PiModel? { chat.availableModels.first { $0.id == id } }

    /// A model that could answer instead: not the one that failed, nor, when
    /// the whole account is the trouble, another from the same provider.
    private func canStandIn(_ model: PiModel) -> Bool {
        guard let failed = message.failedModel else { return true }
        if model.id == failed.id { return false }
        return !(kind.sharedByProvider && model.provider == failed.provider)
    }

    /// The model you used before this one comes first, then your favourites.
    private var standIns: [PiModel] {
        var seen: Set<String> = []
        return (app.preferences.recentModels + app.preferences.favouriteModels).compactMap { id in
            guard seen.insert(id).inserted, let model = available(id), canStandIn(model) else { return nil }
            return model
        }
    }

    private var favourites: [PiModel] {
        app.preferences.favouriteModels.compactMap(available).filter { $0.id != message.failedModel?.id }
    }
    private var recents: [PiModel] {
        app.preferences.recentModels.filter { !app.preferences.favouriteModels.contains($0) }
            .compactMap(available).filter { $0.id != message.failedModel?.id }
    }

    private func send(with model: PiModel?) {
        if let model {
            app.preferences.noteRecent(model.id)
            app.preferences.agent.defaultModel = model.id
        }
        chat.sendAgain(after: message, with: model)
    }

    private var billingPage: URL? {
        switch failed?.provider {
        case "anthropic": URL(string: "https://console.anthropic.com/settings/billing")
        case "openai": URL(string: "https://platform.openai.com/settings/organization/billing")
        case "deepseek": URL(string: "https://platform.deepseek.com/top_up")
        case "openrouter": URL(string: "https://openrouter.ai/settings/credits")
        case "mistral": URL(string: "https://console.mistral.ai/billing")
        case "xai": URL(string: "https://console.x.ai")
        case "google": URL(string: "https://aistudio.google.com/apikey")
        default: nil
        }
    }

    // MARK: View

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 11) {
            Image(systemName: glyph)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(glyphColour)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(sentence)
                    .font(.system(size: DesignValues.shared.number("chat.textSize")))
                    .foregroundStyle(Theme.body)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                if isLatest, !chat.isRunning {
                    Text("Your message is kept. Sending again uses it as is.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.tertiary)
                        .padding(.top, 3)
                }
                actions
                    .padding(.top, 10)
                    .padding(.leading, -9)
                if showDetails {
                    Text(message.text)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.code, in: .rect(cornerRadius: Radius.control, style: .continuous))
                        .padding(.top, 10)
                        .transition(.opacity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy(duration: 0.18), value: showDetails)
    }

    private var actions: some View {
        HStack(spacing: 4) {
            if isLatest, !chat.isRunning {
                if let first = standIns.first {
                    SplitSend(model: first, send: { send(with: first) }) { menuItems }
                } else {
                    MenuOnly(title: "Send again with") { menuItems }
                }
                switch kind {
                case .credits:
                    if let page = billingPage {
                        PlainAction(title: "Add credits", systemImage: "arrow.up.forward.square") { NSWorkspace.shared.open(page) }
                    }
                case .signIn:
                    PlainAction(title: "Open Settings", systemImage: "gearshape") { app.route = .settings }
                case .modelGone:
                    EmptyView()
                default:
                    PlainAction(title: "Try again", systemImage: "arrow.clockwise") { send(with: nil) }
                }
            }
            PlainAction(title: "Details", trailingImage: showDetails ? "chevron.up" : "chevron.down") { showDetails.toggle() }
        }
    }

    @ViewBuilder private var menuItems: some View {
        Group {
            if !favourites.isEmpty {
                Section("Favourites") { ForEach(favourites) { item($0) } }
            }
            if !recents.isEmpty {
                Section("Recent") { ForEach(recents) { item($0) } }
            }
            Menu {
                ForEach(byProvider, id: \.0) { provider, models in
                    Menu {
                        ForEach(models) { item($0, logo: false) }
                    } label: {
                        Label { Text(Provider.named(provider).name) } icon: { MenuLogo(provider: provider) }
                    }
                }
            } label: {
                Label("All models", systemImage: "square.grid.2x2")
            }
            if let failed, kind != .modelGone {
                Divider()
                Button { send(with: nil) } label: {
                    Label("Try \(ModelPanel.shortName(failed)) again", systemImage: "arrow.clockwise")
                }
            }
        }
        .menuIcons()
    }

    private var byProvider: [(String, [PiModel])] {
        let models = chat.availableModels.filter { $0.id != message.failedModel?.id }
        let groups = Dictionary(grouping: models, by: \.provider)
        return groups.keys.sorted { Provider.named($0).name < Provider.named($1).name }
            .map { ($0, groups[$0]!.sorted { $0.name < $1.name }) }
    }

    private func item(_ model: PiModel, logo: Bool = true) -> some View {
        Button { send(with: model) } label: {
            Label { Text(ModelPanel.shortName(model)) } icon: {
                if logo { MenuLogo(provider: model.provider) } else { Image(systemName: "circle").hidden() }
            }
        }
    }
}

/// A provider's logo at menu size.
private struct MenuLogo: View {
    let provider: String

    @MainActor private static func small(_ provider: String) -> NSImage? {
        guard let image = ProviderLogo.image(for: provider)?.copy() as? NSImage else { return nil }
        image.size = NSSize(width: 15, height: 15)
        return image
    }
    var body: some View {
        if let image = Self.small(provider) {
            Image(nsImage: image)
        } else {
            Image(systemName: "circle")
        }
    }
}

/// The main way forward: send with the suggested model, or open the menu
/// beside it to pick another.
private struct SplitSend<Items: View>: View {
    let model: PiModel
    let send: () -> Void
    @ViewBuilder let items: () -> Items
    @ViewState private var hovered = false

    var body: some View {
        HStack(spacing: 0) {
            Button(action: send) {
                HStack(spacing: 7) {
                    ProviderLogo(provider: model.provider, size: 13)
                    Text("Send with \(ModelPanel.shortName(model))")
                }
                .padding(.leading, 11)
                .padding(.trailing, 9)
                .frame(height: 30)
                .contentShape(.rect)
            }
            .buttonStyle(PressableStyle(scale: 0.98))
            .onHover { hovered = $0 }
            .background(hovered ? Theme.hover : .clear)
            .help("Send your message again with \(model.name)")

            Rectangle().fill(Theme.ink.opacity(0.10)).frame(width: 1, height: 16)

            Menu(content: items) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .frame(width: 28, height: 30)
                    .contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .hoverHighlight(radius: 0)
            .fixedSize()
            .help("Send with another model")
            .accessibilityLabel("Send with another model")
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(Theme.text)
        .background(Theme.ink.opacity(0.09))
        .clipShape(.rect(cornerRadius: Radius.row, style: .continuous))
        .fixedSize()
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

/// When no other model is set up yet: just the menu.
private struct MenuOnly<Items: View>: View {
    let title: String
    @ViewBuilder let items: () -> Items

    var body: some View {
        Menu(content: items) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath")
                Text(title)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 11)
            .frame(height: 30)
            .background(Theme.ink.opacity(0.09), in: .rect(cornerRadius: Radius.row, style: .continuous))
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// A quiet text button with an icon, lit on hover.
private struct PlainAction: View {
    let title: String
    var systemImage: String? = nil
    var trailingImage: String? = nil
    let action: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 11.5, weight: .medium)) }
                Text(title)
                if let trailingImage { Image(systemName: trailingImage).font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.tertiary) }
            }
            .font(.system(size: 13))
            .foregroundStyle(hovered ? Theme.text : Theme.secondary)
            .padding(.horizontal, 9)
            .frame(height: 30)
            .hoverFill(hovered)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
    }
}
