import AppKit
import PiKit
import SwiftUI

/// Something a message can point at, written into it as a chip: a skill or
/// command ("/skill:name") or an MCP server ("@name").
struct MessageToken: Identifiable, Hashable {
    enum Kind: Hashable { case command(PiCommand.Source), server }
    /// How it's written in the message: "/skill:agent-desktop", "@aside".
    var text: String
    var title: String
    var detail: String
    var kind: Kind
    var id: String { text }

    var icon: String {
        switch kind {
        case .command(.skill): "book.closed"
        case .command(.prompt): "text.quote"
        case .command(.extension): "puzzlepiece.extension"
        case .server: "server.rack"
        }
    }

    var kindName: String {
        switch kind {
        case .command(.skill): "Skill"
        case .command(.prompt): "Template"
        case .command(.extension): "Command"
        case .server: "MCP server"
        }
    }

    var isServer: Bool { kind == .server }

    init(_ command: PiCommand) {
        text = "/" + command.name
        title = command.title
        detail = command.description
        kind = .command(command.source)
    }

    init(server name: String, detail: String) {
        text = "@" + name
        title = name
        self.detail = detail
        kind = .server
    }

    /// A token seen in a sent message, where only its text is known.
    init?(written text: String, servers: Set<String>) {
        if text.hasPrefix("/skill:"), text.count > 7 {
            self.init(PiCommand(name: String(text.dropFirst()), description: "", source: .skill))
        } else if text.hasPrefix("@"), servers.contains(String(text.dropFirst())) {
            self.init(server: String(text.dropFirst()), detail: "")
        } else {
            return nil
        }
    }

    /// Where tokens can sit in text: after a space, a new line, a bracket or
    /// the start, running up to the first character a name can't hold.
    static let pattern = try! NSRegularExpression(pattern: "(?<![^\\s(\\[])[/@][A-Za-z0-9][A-Za-z0-9:_.\\-]*")

    /// The text split into plain runs and the known tokens in it.
    static func pieces(of text: String, known: (String) -> MessageToken?) -> [(String, MessageToken?)] {
        let ns = text as NSString
        var result: [(String, MessageToken?)] = []
        var cursor = 0
        for match in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            var range = match.range
            var word = ns.substring(with: range)
            // A sentence's full stop isn't part of the name.
            while word.hasSuffix(".") || word.hasSuffix(":") || word.hasSuffix("-") {
                word.removeLast(); range.length -= 1
            }
            guard let token = known(word) else { continue }
            if range.location > cursor {
                result.append((ns.substring(with: NSRange(location: cursor, length: range.location - cursor)), nil))
            }
            result.append((word, token))
            cursor = range.location + range.length
        }
        if cursor < ns.length { result.append((ns.substring(from: cursor), nil)) }
        return result
    }
}

/// The MCP servers Pi connects to for this folder: the global `mcp.json`
/// and the project's `.pi/mcp.json`, minus any turned off.
enum McpServers {
    struct Server: Hashable { var name: String; var detail: String }

    @MainActor private static var cache: [String: (Date, [Server])] = [:]

    @MainActor static func load(folder: String) -> [Server] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let files = [home + "/.pi/agent/mcp.json", folder.isEmpty ? nil : folder + "/.pi/mcp.json"].compactMap { $0 }
        let key = files.joined(separator: "|")
        let stamp = files.compactMap { try? FileManager.default.attributesOfItem(atPath: $0)[.modificationDate] as? Date }.max() ?? .distantPast
        if let (seen, servers) = cache[key], seen == stamp { return servers }
        var byName: [String: Server] = [:]
        var off: Set<String> = []
        for file in files {
            guard let data = FileManager.default.contents(atPath: file),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let servers = root["mcpServers"] as? [String: Any] else { continue }
            for (name, value) in servers {
                let entry = value as? [String: Any] ?? [:]
                if entry["enabled"] as? Bool == false { off.insert(name) } else { off.remove(name) }
                let detail = entry["description"] as? String
                    ?? (entry["url"] as? String) ?? (entry["command"] as? String) ?? ""
                if byName[name] == nil || entry["command"] != nil || entry["url"] != nil {
                    byName[name] = Server(name: name, detail: detail)
                }
            }
        }
        let servers = byName.values.filter { !off.contains($0.name) }.sorted { $0.name < $1.name }
        cache[key] = (stamp, servers)
        return servers
    }
}

/// Lets the composer reach into its text field: focus it, read the word at
/// the cursor, and swap that word for a chip.
@MainActor
final class TokenFieldController {
    fileprivate weak var textView: TokenTextView?
    /// The word being typed at the cursor, when it starts with / or @.
    fileprivate(set) var caretWord: String?

    func focus() {
        guard let textView, let window = textView.window else { return }
        window.makeFirstResponder(textView)
    }

    /// Replaces the word at the cursor with a chip and a space after it.
    func insert(_ token: MessageToken) {
        guard let textView, let storage = textView.textStorage else { return }
        let caret = textView.selectedRange().location
        let range = TokenTextView.wordRange(in: storage.string as NSString, before: caret)
        let chip = NSMutableAttributedString(attributedString: textView.chip(for: token))
        chip.append(NSAttributedString(string: " ", attributes: textView.typingAttributes))
        if textView.shouldChangeText(in: range, replacementString: nil) {
            storage.replaceCharacters(in: range, with: chip)
            textView.setSelectedRange(NSRange(location: range.location + chip.length, length: 0))
            textView.didChangeText()
        }
        focus()
    }
}

/// A message box whose skills and servers sit inside the sentence as chips,
/// right where they were typed. The text it reads and writes is plain: each
/// chip is its token ("/skill:x", "@x"), so drafts save and restore as is.
struct TokenField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var fontSize: CGFloat
    var minLines: Int
    var maxLines: Int
    /// Turns written tokens into chips; nil leaves the word as text.
    var known: (String) -> MessageToken?
    /// Changes when the known tokens do, so the text is read again.
    var knownVersion: Int
    let controller: TokenFieldController
    var onFocus: (Bool) -> Void = { _ in }
    var onCaretWord: (String?) -> Void = { _ in }
    var onSubmit: () -> Void = {}

    @MainActor final class Coordinator: NSObject, @preconcurrency NSTextViewDelegate {
        var parent: TokenField
        /// The text as last written to the binding, to tell its own changes
        /// from outside ones (sent, cleared, restored).
        var written = ""
        var knownVersion = -1
        init(_ parent: TokenField) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? TokenTextView else { return }
            written = view.plainText
            parent.text = written
            view.invalidateIntrinsicContentSize()
            reportCaret(view)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let view = notification.object as? TokenTextView else { return }
            reportCaret(view)
        }

        func reportCaret(_ view: TokenTextView) {
            let range = view.selectedRange()
            var word: String?
            if range.length == 0 {
                let string = view.string as NSString
                let wordRange = TokenTextView.wordRange(in: string, before: range.location)
                let candidate = string.substring(with: wordRange)
                if let first = candidate.first, first == "/" || first == "@" { word = candidate }
            }
            guard word != parent.controller.caretWord else { return }
            parent.controller.caretWord = word
            parent.onCaretWord(word)
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            return false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder

        let view = TokenTextView(usingTextLayoutManager: false)
        view.delegate = context.coordinator
        view.drawsBackground = false
        view.isRichText = true
        view.importsGraphics = false
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.layoutManager?.delegate = view
        // Files dropped on the box go to the composer as attachments.
        view.unregisterDraggedTypes()
        view.registerForDraggedTypes([.string])
        view.onFocus = { [weak coordinator = context.coordinator] in coordinator?.parent.onFocus($0) }
        scroll.documentView = view
        controller.textView = view
        configure(view)
        return scroll
    }

    private func configure(_ view: TokenTextView) {
        view.fontSize = fontSize
        view.placeholder = placeholder
        view.textColor = NSColor(Theme.text)
        view.insertionPointColor = NSColor(Theme.text)
        view.chipInk = NSColor(Theme.ink)
        view.placeholderColor = NSColor(Theme.tertiary)
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let view = scroll.documentView as? TokenTextView else { return }
        controller.textView = view
        let restyle = view.fontSize != fontSize
        configure(view)
        if text != coordinator.written || knownVersion != coordinator.knownVersion || restyle {
            coordinator.knownVersion = knownVersion
            coordinator.written = text
            let caretAtEnd = view.selectedRange().location >= (view.string as NSString).length
            view.setTokens(text, known: known)
            if caretAtEnd { view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0)) }
            view.invalidateIntrinsicContentSize()
        }
        view.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView scroll: NSScrollView, context: Context) -> CGSize? {
        guard let view = scroll.documentView as? TokenTextView else { return nil }
        let width = proposal.width ?? 300
        let lines = view.lineCount(forWidth: width)
        let height = CGFloat(min(max(lines, minLines), maxLines)) * view.lineHeight
        return CGSize(width: width, height: height)
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        (scroll.documentView as? TokenTextView)?.onFocus = nil
    }
}

/// A chip in the text: the image drawn for it, and the token it stands for.
final class TokenAttachment: NSTextAttachment {
    var token: MessageToken?
}

final class TokenTextView: NSTextView, @preconcurrency NSLayoutManagerDelegate {
    var fontSize: CGFloat = 15 {
        didSet { if fontSize != oldValue { applyStyle() } }
    }
    var placeholder = "" { didSet { if placeholder != oldValue { needsDisplay = true } } }
    var placeholderColor = NSColor.tertiaryLabelColor
    var chipInk = NSColor.labelColor
    var onFocus: ((Bool) -> Void)?

    private var font_: NSFont { .systemFont(ofSize: fontSize) }
    /// Every line is this tall, chip or not, so adding one never nudges the text.
    var lineHeight: CGFloat { ceil(font_.ascender - font_.descender) + 7 }
    private var chipHeight: CGFloat { ceil(font_.ascender - font_.descender) + 4 }
    private var baseline: CGFloat { lineHeight - ceil(-font_.descender) - 3.5 }

    private var attributes: [NSAttributedString.Key: Any] {
        [.font: font_, .foregroundColor: textColor ?? .labelColor]
    }

    private func applyStyle() {
        typingAttributes = attributes
        if let storage = textStorage, storage.length > 0 {
            storage.addAttributes([.font: font_], range: NSRange(location: 0, length: storage.length))
        }
    }

    override var textColor: NSColor? {
        didSet { typingAttributes = attributes }
    }

    /// The text with each chip written back as its token.
    var plainText: String {
        guard let storage = textStorage else { return string }
        var out = ""
        storage.enumerateAttributes(in: NSRange(location: 0, length: storage.length)) { attrs, range, _ in
            if let chip = attrs[.attachment] as? TokenAttachment, let token = chip.token {
                out += token.text
            } else {
                out += (storage.string as NSString).substring(with: range)
            }
        }
        return out
    }

    func setTokens(_ text: String, known: (String) -> MessageToken?) {
        let result = NSMutableAttributedString()
        for (piece, token) in MessageToken.pieces(of: text, known: known) {
            if let token {
                result.append(chip(for: token))
            } else {
                result.append(NSAttributedString(string: piece, attributes: attributes))
            }
        }
        textStorage?.setAttributedString(result)
        typingAttributes = attributes
    }

    func chip(for token: MessageToken) -> NSAttributedString {
        let attachment = TokenAttachment()
        attachment.token = token
        let font = NSFont.systemFont(ofSize: fontSize - 2, weight: .medium)
        let title = NSAttributedString(string: token.title, attributes: [.font: font, .foregroundColor: textColor ?? .labelColor])
        let symbol = NSImage(systemSymbolName: token.icon, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: fontSize - 3.5, weight: .medium)
                .applying(.init(paletteColors: [textColor ?? .labelColor])))
        let iconWidth = symbol.map { ceil($0.size.width) } ?? 0
        let height = chipHeight
        let width = ceil(7 + iconWidth + 5 + title.size().width + 8)
        let ink = chipInk
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
            ink.withAlphaComponent(0.09).setFill()
            path.fill()
            if let symbol {
                let size = symbol.size
                symbol.draw(in: NSRect(x: 7, y: (rect.height - size.height) / 2, width: size.width, height: size.height))
            }
            let textSize = title.size()
            title.draw(at: NSPoint(x: 7 + iconWidth + 5, y: (rect.height - textSize.height) / 2 + 0.5))
            return true
        }
        attachment.image = image
        // Centred on the capitals of the words around it.
        attachment.bounds = NSRect(x: 0, y: (font_.capHeight - height) / 2, width: width, height: height)
        let string = NSMutableAttributedString(attachment: attachment)
        string.addAttributes(attributes, range: NSRange(location: 0, length: string.length))
        return string
    }

    /// The run of non-space characters just before `caret`, stopping at a chip.
    static func wordRange(in string: NSString, before caret: Int) -> NSRange {
        var start = min(caret, string.length)
        while start > 0 {
            let character = string.character(at: start - 1)
            if character == 32 || character == 10 || character == 9 || character == 0xFFFC { break }
            start -= 1
        }
        return NSRange(location: start, length: min(caret, string.length) - start)
    }

    func lineCount(forWidth width: CGFloat) -> Int {
        guard let layoutManager, let container = textContainer else { return 1 }
        if abs(container.size.width - width) > 0.5 {
            container.size = NSSize(width: width, height: .greatestFiniteMagnitude)
        }
        layoutManager.ensureLayout(for: container)
        var lines = 0
        var index = 0
        let glyphs = layoutManager.numberOfGlyphs
        while index < glyphs {
            var range = NSRange()
            layoutManager.lineFragmentRect(forGlyphAt: index, effectiveRange: &range)
            index = NSMaxRange(range)
            lines += 1
        }
        if layoutManager.extraLineFragmentTextContainer != nil || lines == 0 { lines += 1 }
        return lines
    }

    // Every line the same height, with the text on the same baseline.
    func layoutManager(_ layoutManager: NSLayoutManager,
                       shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
                       lineFragmentUsedRect: UnsafeMutablePointer<NSRect>,
                       baselineOffset: UnsafeMutablePointer<CGFloat>,
                       in textContainer: NSTextContainer,
                       forGlyphRange glyphRange: NSRange) -> Bool {
        lineFragmentRect.pointee.size.height = lineHeight
        lineFragmentUsedRect.pointee.size.height = lineHeight
        baselineOffset.pointee = baseline
        return true
    }

    // Pasted text comes in plain, in the box's own style.
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { onFocus?(true) }
        return became
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { onFocus?(false) }
        return resigned
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !placeholder.isEmpty else { return }
        let text = NSAttributedString(string: placeholder, attributes: [.font: font_, .foregroundColor: placeholderColor])
        text.draw(at: NSPoint(x: 0, y: baseline - font_.ascender))
    }
}

/// Turns what was typed into what Pi gets, and back for showing it.
///
/// Pi runs a skill or command only at the very start of a message, so the
/// first one typed mid-sentence is also put in front; the words stay as
/// written. Any further skills are named at the end, and each @server gets
/// a short note naming its tools, so the agent knows what's meant.
enum OutgoingMessage {
    static func compose(_ draft: String, known: [String: MessageToken]) -> String {
        let tokens = MessageToken.pieces(of: draft, known: { known[$0] }).compactMap(\.1)
        var commands: [MessageToken] = []
        var servers: [MessageToken] = []
        for token in tokens {
            if token.isServer { if !servers.contains(token) { servers.append(token) } }
            else if !commands.contains(token) { commands.append(token) }
        }
        var text = draft
        if let first = commands.first, !draft.hasPrefix(first.text + " "), draft != first.text {
            text = first.text + " " + text
        }
        if commands.count > 1 {
            text += "\n\nAlso use: " + commands.dropFirst().map(\.title).joined(separator: ", ") + "."
        }
        for server in servers {
            text += "\n\n(\(server.text) is the \(server.title) MCP server: its tools start with mcp__\(server.title)__.)"
        }
        return text
    }

    /// A sent message read back: the words as typed, the command Pi ran
    /// when it isn't also in the words, and the servers it named.
    struct Read {
        var leadingCommand: String?
        var body: String
        var servers: Set<String>
    }

    private static let serverNote = try! NSRegularExpression(pattern: "\\n\\n\\(@([A-Za-z0-9][A-Za-z0-9_.\\-]*) is the [^\\n]* MCP server: its tools start with mcp__[^\\n]*\\.\\)$")
    private static let alsoNote = try! NSRegularExpression(pattern: "\\n\\nAlso use: [^\\n]*\\.$")

    static func read(_ text: String) -> Read {
        var body = text
        var servers: Set<String> = []
        while true {
            let ns = body as NSString
            let range = NSRange(location: 0, length: ns.length)
            if let match = serverNote.firstMatch(in: body, range: range) {
                servers.insert(ns.substring(with: match.range(at: 1)))
                body = ns.substring(to: match.range.location)
            } else if let match = alsoNote.firstMatch(in: body, range: range) {
                body = ns.substring(to: match.range.location)
            } else { break }
        }
        guard let (command, rest) = PiCommand.leading(body) else {
            return Read(leadingCommand: nil, body: body, servers: servers)
        }
        // Typed mid-sentence and put in front for Pi: show it where it was.
        let inWords = MessageToken.pieces(of: rest) { word in
            word == "/" + command ? MessageToken(PiCommand(name: command, description: "", source: .skill)) : nil
        }
        if inWords.contains(where: { $0.1 != nil }) {
            return Read(leadingCommand: nil, body: rest, servers: servers)
        }
        return Read(leadingCommand: command, body: rest, servers: servers)
    }

    /// Words with their tokens drawn inline, as they were in the box.
    @MainActor static func text(_ body: String, servers: Set<String>) -> Text {
        var result = Text(verbatim: "")
        for (piece, token) in MessageToken.pieces(of: body, known: { MessageToken(written: $0, servers: servers) }) {
            if let token {
                let chip = Text("\(Image(systemName: token.icon)) \(token.title)")
                    .fontWeight(.medium)
                    .foregroundStyle(Theme.secondary)
                result = Text("\(result)\(chip)")
            } else {
                result = Text("\(result)\(Text(verbatim: piece))")
            }
        }
        return result
    }
}
