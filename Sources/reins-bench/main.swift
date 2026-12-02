import AppKit
import Foundation
import PiKit
@testable import ReinsCore

// Measures what the transcript pays per redraw, the old way and the new,
// on a long synthetic chat. Run: swift run -c release reins-bench

func time(_ label: String, runs: Int, _ body: () -> Void) -> Double {
    body()
    let start = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<runs { body() }
    let each = Double(DispatchTime.now().uptimeNanoseconds - start) / Double(runs) / 1_000
    print(String(format: "  %-44@ %10.2f µs", label as NSString, each))
    return each
}

/// A chat shaped like a real one: question, narration, runs of steps, answer.
func makeChat(turns: Int) -> [ChatMessage] {
    var messages: [ChatMessage] = []
    for turn in 0..<turns {
        messages.append(ChatMessage(role: .user, text: "Question \(turn): what does this do and why?"))
        for run in 0..<3 {
            messages.append(ChatMessage(role: .assistant, text: "Let me look at part \(run)."))
            var work = ChatMessage(role: .work, text: "")
            work.steps = (0..<4).map { WorkStep(id: "t\(turn)-\(run)-\($0)", kind: .tool(name: "bash"), status: .done) }
            messages.append(work)
        }
        messages.append(ChatMessage(role: .assistant, text: String(repeating: "Here is the answer. ", count: 30)))
    }
    return messages
}

// The old way: each row works out its own context.
func oldRows(_ messages: [ChatMessage]) -> Int {
    var sink = 0
    for index in messages.indices {
        let gap: Double = index == 0 ? 0 : (messages[index].role == .user || messages[index - 1].role == .user ? 32 : 14)
        let ends = messages[index].role == .user || index == messages.count - 1 || messages[index + 1].role == .user
        if messages[index].role == .work {
            let question = messages[..<index].last { $0.role == .user }?.text ?? ""
            let next = messages[(index + 1)...].first { $0.role != .work }
            let after = next.map { $0.role == .assistant ? $0.text : "" } ?? ""
            sink &+= question.utf8.count &+ after.utf8.count
        }
        sink &+= Int(gap) &+ (ends ? 1 : 0)
    }
    return sink
}

print("Transcript row layout, per redraw")
var results: [(String, Double, Double)] = []
for turns in [50, 200, 1000] {
    let chat = makeChat(turns: turns)
    print("\(chat.count) messages")
    let old = time("old: each row searches its neighbours", runs: turns >= 1000 ? 3 : 20) { _ = oldRows(chat) }
    let new = time("new: one pass for the whole chat", runs: 200) { _ = TranscriptRow.layout(chat) }
    results.append(("\(chat.count) messages", old, new))
}

print("\nAttached image, per row draw")
let size = 3000
let context = CGContext(data: nil, width: size, height: size / 2, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
for i in 0..<400 {
    context.setFillColor(CGColor(red: CGFloat(i % 7) / 7, green: CGFloat(i % 11) / 11, blue: CGFloat(i % 13) / 13, alpha: 1))
    context.fill(CGRect(x: (i * 37) % size, y: (i * 53) % (size / 2), width: 180, height: 120))
}
let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
let oldImage = time("old: decode full image and draw it", runs: 10) {
    let image = NSImage(data: png)!
    let target = NSImage(size: NSSize(width: 280, height: 140))
    target.lockFocus(); image.draw(in: NSRect(x: 0, y: 0, width: 280, height: 140)); target.unlockFocus()
}
let newImage = MainActor.assumeIsolated {
    time("new: cached thumbnail, drawn", runs: 1000) {
        let image = ImageThumbnails.image(png)!
        let target = NSImage(size: NSSize(width: 280, height: 140))
        target.lockFocus(); image.draw(in: NSRect(x: 0, y: 0, width: 280, height: 140)); target.unlockFocus()
    }
}

print("\nSummary")
for (label, old, new) in results { print(String(format: "  rows, %@: %.0f× faster", label as NSString, old / new)) }
print(String(format: "  image row: %.0f× faster", oldImage / newImage))
