import AppKit
import SwiftUI
import PiKit
@testable import ReinsCore

/// Thinking as a short slider: a small track with a tick per level the
/// model offers, and the chosen level named beside it. Click a tick or drag;
/// it snaps with a light trackpad tick and the thumb springs into place.
/// While pointing at a tick, the name previews that level. The arrow keys
/// step through the levels.
struct ThinkingSlider: View {
    let levels: [String]
    let selected: String
    var trackWidth: CGFloat = 150
    let pick: (String) -> Void

    @ViewState private var hovered: Int?
    @ViewState private var dragging = false
    @FocusState private var focused: Bool

    private let thumb: CGFloat = 14
    private let height: CGFloat = 20

    var body: some View {
        let selectedIndex = levels.firstIndex(of: selected) ?? 0
        let previewIndex = dragging ? selectedIndex : hovered ?? selectedIndex

        HStack(spacing: 12) {
            track(selectedIndex)
            Text(Self.name(levels.indices.contains(previewIndex) ? levels[previewIndex] : selected))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(previewIndex == selectedIndex ? Theme.text : Theme.secondary)
                .monospacedDigit()
                .frame(width: 58, alignment: .leading)
                .contentTransition(.opacity)
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        .animation(.spring(response: 0.28, dampingFraction: 0.75), value: selected)
        .animation(.easeOut(duration: 0.1), value: hovered)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: dragging)
        .accessibilityElement()
        .accessibilityLabel("Thinking")
        .accessibilityValue(Self.name(selected))
        .accessibilityAdjustableAction { direction in
            step(direction == .increment ? 1 : -1)
        }
    }

    private func track(_ selectedIndex: Int) -> some View {
        let width = trackWidth
        let mid = height / 2
        return ZStack(alignment: .topLeading) {
            // Track, then the filled part up to the chosen level.
            Capsule()
                .fill(Theme.controlHover)
                .frame(width: width, height: 2)
                .position(x: thumb / 2 + width / 2, y: mid)
            Capsule()
                .fill(Theme.secondary)
                .frame(width: x(selectedIndex) - thumb / 2, height: 2)
                .position(x: thumb / 2 + (x(selectedIndex) - thumb / 2) / 2, y: mid)

            ForEach(levels.indices, id: \.self) { index in
                let isHovered = index == hovered
                Circle()
                    .fill(index <= selectedIndex ? Theme.text : Theme.tertiary.opacity(0.7))
                    .frame(width: isHovered ? 6 : 4, height: isHovered ? 6 : 4)
                    .position(x: x(index), y: mid)
            }

            Circle()
                .fill(Color.white)
                .frame(width: thumb, height: thumb)
                .shadow(color: .black.opacity(0.4), radius: 2.5, y: 1)
                .scaleEffect(dragging ? 1.15 : 1)
                .position(x: x(selectedIndex), y: mid)
        }
        .frame(width: width + thumb, height: height)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    dragging = true
                    choose(index(at: value.location.x))
                }
                .onEnded { _ in dragging = false }
        )
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): hovered = index(at: point.x)
            case .ended: hovered = nil
            }
        }
    }

    private func x(_ index: Int) -> CGFloat {
        guard levels.count > 1 else { return thumb / 2 + trackWidth / 2 }
        return thumb / 2 + trackWidth * CGFloat(index) / CGFloat(levels.count - 1)
    }

    private func index(at x: CGFloat) -> Int {
        guard levels.count > 1 else { return 0 }
        let fraction = (x - thumb / 2) / max(1, trackWidth)
        return min(max(Int((fraction * CGFloat(levels.count - 1)).rounded()), 0), levels.count - 1)
    }

    private func choose(_ index: Int) {
        let level = levels[index]
        guard level != selected else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        pick(level)
    }

    private func step(_ delta: Int) {
        let current = levels.firstIndex(of: selected) ?? 0
        choose(min(max(current + delta, 0), levels.count - 1))
    }

    static func name(_ level: String) -> String {
        switch level {
        case "xhigh": "X-High"
        default: level.capitalized
        }
    }
}
