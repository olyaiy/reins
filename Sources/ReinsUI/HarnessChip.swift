import PiKit
import SwiftUI
@testable import ReinsCore

/// Which agent program the chat runs on, beside the model. Shown only when
/// more than one is installed. In a new chat it switches; once the chat has
/// started it names the harness and stays put.
struct HarnessChip: View {
    let chat: ChatSession
    @Environment(AppModel.self) private var model
    @ViewState private var hovered = false

    var body: some View {
        let installed = Harness.installed
        if installed.count > 1 {
            Menu {
                ForEach(installed) { harness in
                    Button {
                        model.switchHarness(to: harness)
                    } label: {
                        Label {
                            Text(harness.name)
                        } icon: {
                            Image(systemName: harness == chat.harness ? "checkmark" : HarnessMark.symbol(harness))
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    HarnessMark(harness: chat.harness)
                    Text(chat.harness.name)
                        .lineLimit(1)
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(hovered && canSwitch ? Theme.text : Theme.secondary)
                .padding(.horizontal, 9)
                .frame(height: 32)
                .background(hovered && canSwitch ? Theme.selected : .clear, in: .rect(cornerRadius: Radius.control, style: .continuous))
                .contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(!canSwitch)
            .onHover { hovered = $0 }
            .help(canSwitch ? "Harness: the agent that runs this chat" : "\(chat.harness.name) runs this chat")
            .accessibilityLabel("Harness: \(chat.harness.name)")
        }
    }

    /// Only a chat nobody has written in yet can move.
    private var canSwitch: Bool { chat.isUntouched }
}

/// A harness's mark: the maker's logo where there is one.
struct HarnessMark: View {
    let harness: Harness

    var body: some View {
        switch harness {
        case .claudeCode:
            ProviderLogo(provider: "anthropic", size: 13)
                .frame(width: 15, height: 15)
        case .pi:
            Text("π")
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .frame(width: 15, height: 15)
        }
    }

    /// For menus, which take symbols.
    static func symbol(_ harness: Harness) -> String {
        switch harness {
        case .pi: "terminal"
        case .claudeCode: "asterisk"
        }
    }
}
