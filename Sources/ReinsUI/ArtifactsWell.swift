import SwiftUI
@testable import ReinsCore

/// The right-hand well, kept for what an agent makes: artifacts, previews,
/// files. Empty for now.
struct ArtifactsWell: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Artifacts")
                    .font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
                IconButton(systemImage: "sidebar.right", label: "Hide panel (⌘\\)") { model.togglePanel() }
            }
            .padding(.leading, 16)
            .padding(.trailing, 10)
            .frame(height: Chrome.headerHeight)

            VStack(spacing: 10) {
                Image(systemName: "square.on.square")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(Theme.tertiary)
                Text("What the agent makes will show up here.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(WellBackground())
    }
}
