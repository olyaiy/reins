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
    static func load(_ providers: [NSItemProvider], into add: @escaping @MainActor ([ImageAttachment]) -> Void,
                     otherFiles: (@MainActor ([URL]) -> Void)? = nil) {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    if isImageFile(url), let image = fromFile(url) {
                        Task { @MainActor in add([image]) }
                    } else if let otherFiles {
                        Task { @MainActor in otherFiles([url]) }
                    }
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
