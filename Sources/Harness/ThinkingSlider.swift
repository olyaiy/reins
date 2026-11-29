import AppKit
import SwiftUI

/// Thinking as a slider: one stop per level the model offers. Click a
/// stop or drag along the track; it snaps, with a light trackpad tick, and
/// the thumb springs into place. The arrow keys step through the levels.
struct ThinkingSlider: View {
    let levels: [String]
    let selected: String
    let pick: (String) -> Void

    @ViewState private var hovered: Int?
    @ViewState private var dragging = false
    @FocusState private var focused: Bool

    private let inset: CGFloat = 10
    private let trackY: CGFloat = 12

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let selectedIndex = levels.firstIndex(of: selected) ?? 0

            ZStack(alignment: .topLeading) {
                // Track, then the filled part up to the chosen level.
                Capsule()
                    .fill(Theme.raised)
                    .frame(width: max(0, width - inset * 2), height: 4)
                    .position(x: width / 2, y: trackY)
                Capsule()
                    .fill(Theme.text.opacity(0.45))
                    .frame(width: max(0, x(selectedIndex, width) - inset), height: 4)
                    .position(x: inset + max(0, x(selectedIndex, width) - inset) / 2, y: trackY)

                ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                    let isOn = index == selectedIndex
                    let isHovered = index == hovered
                    Circle()
                        .fill(index <= selectedIndex ? Theme.text.opacity(0.7) : Theme.tertiary.opacity(0.6))
                        .frame(width: isHovered ? 8 : 5, height: isHovered ? 8 : 5)
                        .position(x: x(index, width), y: trackY)
                    Text(Self.name(level))
                        .font(.system(size: 11, weight: isOn ? .semibold : .regular))
                        .foregroundStyle(isOn ? Theme.text : isHovered ? Theme.nav : Theme.tertiary)
                        .fixedSize()
                        .position(x: x(index, width), y: trackY + 20)
                }

                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.08)))
                    .scaleEffect(dragging ? 1.18 : 1)
                    .position(x: x(selectedIndex, width), y: trackY)
            }
            .frame(width: width, height: 44)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragging = true
                        choose(index(at: value.location.x, width))
                    }
                    .onEnded { _ in dragging = false }
            )
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): hovered = index(at: point.x, width)
                case .ended: hovered = nil
                }
            }
        }
        .frame(height: 44)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        .animation(.spring(response: 0.28, dampingFraction: 0.75), value: selected)
        .animation(.easeOut(duration: 0.12), value: hovered)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: dragging)
        .accessibilityElement()
        .accessibilityLabel("Thinking")
        .accessibilityValue(Self.name(selected))
        .accessibilityAdjustableAction { direction in
            step(direction == .increment ? 1 : -1)
        }
    }

    private func x(_ index: Int, _ width: CGFloat) -> CGFloat {
        guard levels.count > 1 else { return width / 2 }
        return inset + (width - inset * 2) * CGFloat(index) / CGFloat(levels.count - 1)
    }

    private func index(at x: CGFloat, _ width: CGFloat) -> Int {
        guard levels.count > 1 else { return 0 }
        let fraction = (x - inset) / max(1, width - inset * 2)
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
