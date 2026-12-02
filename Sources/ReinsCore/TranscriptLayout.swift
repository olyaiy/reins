import AppKit
import ImageIO
import PiKit

/// What each transcript row needs to know about its neighbours, worked out
/// for the whole chat in one pass.
///
/// Rows used to look these up themselves: a run of steps searched back
/// through every earlier message for the question it answered. That's
/// quadratic in the chat's length, paid on every redraw, which is every
/// streamed token and every scroll step that brings rows in.
struct TranscriptRow {
    /// Space above the row: tight within a reply, roomier between turns.
    var gap: Double
    /// The last piece of a turn, which carries the copy button.
    var endsTurn: Bool
    /// For a run of steps: the question it was answering.
    var question: String
    /// For a run of steps: what the agent said right after, or nil while
    /// that's still being written.
    var after: String?

    static func layout(_ messages: [ChatMessage]) -> [TranscriptRow] {
        let count = messages.count
        var rows = [TranscriptRow](repeating: TranscriptRow(gap: 0, endsTurn: false, question: "", after: ""), count: count)
        // Forward: gaps, and the latest question.
        var question = ""
        for index in 0..<count {
            let role = messages[index].role
            if index > 0 {
                rows[index].gap = role == .user || messages[index - 1].role == .user ? 32 : 14
            }
            if role == .work { rows[index].question = question }
            if role == .user { question = messages[index].text }
        }
        // Backward: turn ends, and the next text after each run.
        var nextText: String? = ""
        for index in stride(from: count - 1, through: 0, by: -1) {
            let message = messages[index]
            rows[index].endsTurn = message.role == .user || index == count - 1 || messages[index + 1].role == .user
            switch message.role {
            case .work:
                rows[index].after = nextText
            case .assistant:
                nextText = message.isStreaming ? nil : message.text
            case .user, .error:
                nextText = ""
            }
        }
        return rows
    }
}

/// Small, decoded copies of attached images, made once. Rows used to decode
/// the full-size image every time they were drawn, scrolling included.
@MainActor
enum ImageThumbnails {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 300
        return cache
    }()

    /// A cheap identity for image data: its size and a sample of its bytes.
    static func key(_ data: Data, maxPixel: Int) -> NSString {
        var hasher = Hasher()
        hasher.combine(data.count)
        hasher.combine(data.prefix(256))
        hasher.combine(data.suffix(256))
        hasher.combine(maxPixel)
        return String(hasher.finalize()) as NSString
    }

    static func image(_ data: Data, maxPixel: Int = 560) -> NSImage? {
        let key = key(data, maxPixel: maxPixel)
        if let cached = cache.object(forKey: key) { return cached }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixel,
              ] as CFDictionary)
        else { return nil }
        let image = NSImage(cgImage: thumbnail, size: NSSize(width: thumbnail.width / 2, height: thumbnail.height / 2))
        cache.setObject(image, forKey: key)
        return image
    }
}
