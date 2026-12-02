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
        // Measured from the window's top edge, not below the title bar area.
        .overlay(alignment: .topTrailing) { LiveStatusPill(model: model).ignoresSafeArea() }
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
                // A quiet note in the title bar line, not a badge.
                HStack(spacing: 4) {
                    Image(systemName: content.icon)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(content.tint)
                        .symbolEffect(.pulse, isActive: live.status == .building || live.status == .restarting)
                    Text(content.text)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                // In the header line, just left of the panel button.
                .frame(height: Chrome.headerHeight)
                .padding(.top, Chrome.inset)
                .padding(.trailing, Chrome.inset + 10 + 30 + 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .help(help)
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

    /// The whole story, on hover.
    private var help: String {
        switch live.status {
        case .failed(let message, let file): (file.map { "\($0): " } ?? "") + message
        case .waitingForReply: "The update applies when the reply finishes."
        default: live.lastLog.isEmpty ? "" : String(live.lastLog.suffix(2000))
        }
    }

    private var content: (icon: String, text: String, tint: Color)? {
        switch live.status {
        case .idle: nil
        case .building: ("hammer", "Building", .secondary)
        case .reloaded(let seconds): ("checkmark", String(format: "%.1f s", seconds), .green)
        case .failed(_, let file): ("exclamationmark.triangle.fill", file.map { "\($0) failed" } ?? "Build failed", .orange)
        case .needsRestart: ("arrow.clockwise", "Update", .secondary)
        case .restarting: ("hammer", "Updating", .secondary)
        case .waitingForReply: ("clock", "Update waiting", .secondary)
        }
    }
}
