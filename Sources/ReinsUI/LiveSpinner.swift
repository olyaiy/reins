import SwiftUI
@testable import ReinsCore

extension Theme {
    /// The colour of anything under way: an orange that reads on both modes.
    @MainActor static var working: Color {
        Appearance.shared.isDark ? Color(red: 0xEB / 255, green: 0x83 / 255, blue: 0x3F / 255)
            : Color(red: 0xD0 / 255, green: 0x66 / 255, blue: 0x1E / 255)
    }
}

/// The one sign that something is under way: an orange arc turning on a faint
/// ring. Used wherever a chat, a step or a reply is still running.
struct LiveSpinner: View {
    var size: CGFloat = 12
    var lineWidth: CGFloat = 1.8
    @ViewState private var turning = false

    var body: some View {
        ZStack {
            Circle().stroke(Theme.working.opacity(0.2), lineWidth: lineWidth)
            Circle().trim(from: 0, to: 0.3)
                .stroke(Theme.working, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(turning ? 360 : 0))
        }
        .frame(width: size, height: size)
        .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: turning)
        .onAppear { turning = true }
        .accessibilityElement()
        .accessibilityLabel("Working")
    }
}
