import AppKit
import ImageIO
import PiKit
import SwiftUI
import UniformTypeIdentifiers

/// Turns pasted, dropped or chosen images into attachments Pi can send.
enum ImageImport {
    /// Providers accept up to about 5 MB per image once base64-encoded, so
    /// anything larger, or wider than this, is scaled down first.
    private static let maxBytes = 3_700_000
    private static let maxSide = 2048
    private static let sendable: Set<String> = ["image/png", "image/jpeg", "image/gif", "image/webp"]

    /// What ⌘V should attach: image files, a copied path to an image file,
    /// or raw image data such as a screenshot. Empty when it's just text.
    @MainActor static func fromPasteboard(_ pasteboard: NSPasteboard = .general) -> [ImageAttachment] {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
            let images = urls.filter(isImageFile).compactMap(fromFile)
            if !images.isEmpty { return images }
        }
        if let text = pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) {
            let url = URL(fileURLWithPath: (text as NSString).expandingTildeInPath)
            if !text.contains("\n"), isImageFile(url), FileManager.default.fileExists(atPath: url.path) {
                return fromFile(url).map { [$0] } ?? []
            }
            if !text.isEmpty { return [] }
        }
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            if let data = pasteboard.data(forType: type), let image = normalize(data) { return [image] }
        }
        return []
    }

    static func fromFile(_ url: URL) -> ImageAttachment? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return normalize(data)
    }

    static func isImageFile(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) ?? false
    }

    /// Loads dropped items, then hands the images back on the main actor.
    static func load(_ providers: [NSItemProvider], into add: @escaping @MainActor ([ImageAttachment]) -> Void) {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url, isImageFile(url), let image = fromFile(url) else { return }
                    Task { @MainActor in add([image]) }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    guard let data, let image = normalize(data) else { return }
                    Task { @MainActor in add([image]) }
                }
            }
        }
    }

    /// Keeps PNG, JPEG, GIF and WebP under the size limits as they are;
    /// converts or scales everything else.
    static func normalize(_ data: Data) -> ImageAttachment? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let typeID = CGImageSourceGetType(source) as String?,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else { return nil }
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        let mime = UTType(typeID)?.preferredMIMEType ?? ""

        if sendable.contains(mime), data.count <= maxBytes, max(width, height) <= maxSide {
            return ImageAttachment(data: data, mimeType: mime)
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: min(max(width, height), maxSide),
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        if let png = encode(image, as: .png), png.count <= maxBytes {
            return ImageAttachment(data: png, mimeType: "image/png")
        }
        guard let jpeg = encode(image, as: .jpeg, quality: 0.85) else { return nil }
        return ImageAttachment(data: jpeg, mimeType: "image/jpeg")
    }

    private static func encode(_ image: CGImage, as type: UTType, quality: Double? = nil) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else { return nil }
        let options = quality.map { [kCGImageDestinationLossyCompressionQuality: $0] as CFDictionary }
        CGImageDestinationAddImage(destination, image, options)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    @MainActor static func choose() -> [ImageAttachment] {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return [] }
        return panel.urls.compactMap(fromFile)
    }
}

/// Catches ⌘V while the composer has focus. When the clipboard holds an
/// image it becomes an attachment; plain text pastes as usual.
@MainActor
final class PasteMonitor {
    var isFocused = false
    /// Runs on ⌘Return while the composer has focus.
    var onCommandReturn: (() -> Void)?
    private var token: Any?

    func install(_ add: @escaping @MainActor ([ImageAttachment]) -> Void) {
        guard token == nil else { return }
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let command = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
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
                if let image = NSImage(data: data) {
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
