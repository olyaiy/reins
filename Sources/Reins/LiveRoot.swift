import SwiftUI
@testable import ReinsCore

/// The window's content: whichever copy of the UI is current. When the live
/// reloader swaps in a rebuilt copy, the generation changes and SwiftUI
/// builds the window again from the new code. The model is outside the UI,
/// so chats and settings carry straight over.
struct LiveRoot: View {
    let model: AppModel
    private var live = LiveReload.shared

    init(model: AppModel) { self.model = model }

    var body: some View {
        Group {
            if let root = live.root {
                root.make().id(live.generation)
            }
        }
        .environment(model)
        // Top right, under the header: clear of the composer and the send button.
        .overlay(alignment: .topTrailing) { LiveStatusPill(model: model) }
    }
}

/// Developer mode's only chrome: a small pill in the corner while building,
/// briefly after a reload, and while something needs attention. It lives in
/// the app, not the UI, so it still works when a rebuilt UI fails.
private struct LiveStatusPill: View {
    let model: AppModel
    private var live = LiveReload.shared
    @ViewState private var visible = false
    @ViewState private var hideTask: Task<Void, Never>?

    init(model: AppModel) { self.model = model }

    var body: some View {
        Group {
            if visible, let content {
                HStack(spacing: 8) {
                    Image(systemName: content.icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(content.tint)
                        .symbolEffect(.pulse, isActive: live.status == .building || live.status == .restarting)
                    Text(content.text)
                        .font(.system(size: 12))
                        .lineLimit(2)
                        .frame(maxWidth: 320, alignment: .leading)
                    if live.status == .needsRestart {
                        Button("Restart") { live.restart(saving: model) }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.regularMaterial, in: .capsule)
                .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                .padding(.top, 52)
                .padding(.trailing, 18)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .help(live.lastLog.isEmpty ? "" : String(live.lastLog.suffix(2000)))
            }
        }
        .animation(.snappy(duration: 0.2), value: visible)
        .onChange(of: live.status) { _, status in
            hideTask?.cancel()
            visible = status != .idle
            if case .reloaded = status {
                hideTask = Task {
                    try? await Task.sleep(for: .seconds(1.6))
                    if !Task.isCancelled { visible = false }
                }
            }
        }
    }

    private var content: (icon: String, text: String, tint: Color)? {
        switch live.status {
        case .idle: nil
        case .building: ("hammer", "Building…", .secondary)
        case .reloaded(let seconds): ("checkmark.circle.fill", String(format: "Reloaded in %.1f s", seconds), .green)
        case .failed(let message, let file): ("exclamationmark.triangle.fill", (file.map { "\($0): " } ?? "") + message, .orange)
        case .needsRestart: ("arrow.clockwise.circle", "App code changed", .secondary)
        case .restarting: ("arrow.clockwise", "Rebuilding the app…", .secondary)
        }
    }
}
