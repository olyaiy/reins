import AppKit
import ImageIO
import PiKit
import SwiftUI
import UniformTypeIdentifiers
@testable import ReinsCore

/// Catches keys the composer handles itself while it has focus: ⌘V for
/// images, ⌘Return to steer, Shift-Return for a new line. When the clipboard holds an
/// image it becomes an attachment; plain text pastes as usual.
@MainActor
final class PasteMonitor {
    var isFocused = false
    /// Runs on ⌘Return while the composer has focus.
    var onCommandReturn: (() -> Void)?
    enum Key { case up, down, enter, tab, escape }
    /// Plain arrow, Return, Tab and Esc presses while the composer has focus,
    /// for menus that open from it. Returns true when it used the key.
    var onKey: ((Key) -> Bool)?
    private var token: Any?

    func install(_ add: @escaping @MainActor ([ImageAttachment]) -> Void) {
        guard token == nil else { return }
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let command = flags == .command
            let plain = flags.subtracting([.function, .numericPad]).isEmpty
            if plain {
                let key: Key? = switch event.keyCode {
                case 126: .up
                case 125: .down
                case 36, 76: .enter
                case 48: .tab
                case 53: .escape
                default: nil
                }
                if let key {
                    let handled = MainActor.assumeIsolated { () -> Bool in
                        guard let self, self.isFocused, let onKey = self.onKey else { return false }
                        return onKey(key)
                    }
                    if handled { return nil }
                }
            }
            // Shift-Return: a new line at the cursor instead of sending.
            if flags == .shift, event.keyCode == 36 || event.keyCode == 76 {
                let handled = MainActor.assumeIsolated { () -> Bool in
                    guard let self, self.isFocused,
                          let editor = NSApp.keyWindow?.firstResponder as? NSTextView
                    else { return false }
                    editor.insertNewlineIgnoringFieldEditor(nil)
                    return true
                }
                return handled ? nil : event
            }
            // ⌘Return: Return and Enter key codes.
            if command, event.keyCode == 36 || event.keyCode == 76 {
                let handled = MainActor.assumeIsolated { () -> Bool in
                    guard let self, self.isFocused, let action = self.onCommandReturn else { return false }
                    action()
                    return true
                }
                return handled ? nil : event
            }
            let isPaste = command && event.charactersIgnoringModifiers?.lowercased() == "v"
            guard isPaste else { return event }
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.isFocused else { return false }
                let images = ImageImport.fromPasteboard()
                guard !images.isEmpty else { return false }
                add(images)
                return true
            }
            return handled ? nil : event
        }
    }

    func remove() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
    }
}

/// Thumbnails of what's attached, each removable.
struct AttachmentStrip: View {
    @Binding var attachments: [ImageAttachment]
    var warning: String?

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(attachments) { attachment in
                AttachmentThumb(data: attachment.data) {
                    withAnimation(.snappy(duration: 0.18)) {
                        attachments.removeAll { $0.id == attachment.id }
                    }
                }
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            if let warning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.live)
                    .padding(.bottom, 4)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct AttachmentThumb: View {
    let data: Data
    let remove: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        Group {
            if let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Theme.control
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(.rect(cornerRadius: Radius.row, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
                .strokeBorder(Theme.ink.opacity(0.08))
        )
        .overlay(alignment: .topTrailing) {
            Button(action: remove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Theme.window)
                    .frame(width: 18, height: 18)
                    .background(Theme.text, in: .circle)
            }
            .buttonStyle(PressableStyle(scale: 0.85))
            .opacity(hovered ? 1 : 0)
            .offset(x: 6, y: -6)
            .accessibilityLabel("Remove image")
        }
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
    }
}

/// Images in a sent message, shown above its text.
struct MessageImages: View {
    let images: [Data]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(images.enumerated()), id: \.offset) { _, data in
                // A small decoded copy, made once, not the full image per draw.
                if let image = ImageThumbnails.image(data, maxPixel: images.count == 1 ? 560 : 280) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: images.count == 1 ? 280 : 140, maxHeight: images.count == 1 ? 220 : 140)
                        .clipShape(.rect(cornerRadius: Radius.well - 4, style: .continuous))
                }
            }
        }
    }
}
