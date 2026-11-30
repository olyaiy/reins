import Foundation

/// One block of a reply: a heading, paragraph, list item, quote, code,
/// table or rule. Once a block is finished it never changes, so its view
/// never redraws.
public struct MarkdownBlock: Identifiable, Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case paragraph
        case heading(level: Int)
        case bullet(indent: Int)
        case ordered(indent: Int, number: String)
        case quote
        case code(language: String)
        case table
        case rule
    }

    public let id: Int
    public var kind: Kind
    /// The block's source: prose without its marker, or the code itself.
    public var source: String
    /// Inline markdown (bold, italics, links, `code`) for prose blocks.
    public var inline: AttributedString

    /// Rows of cells, for tables; the divider row is left out.
    public var rows: [[AttributedString]] {
        source.split(separator: "\n").compactMap { line -> [AttributedString]? in
            let cells = line.trimmingCharacters(in: .whitespaces)
                .trimmingCharacters(in: CharacterSet(charactersIn: "|"))
                .components(separatedBy: "|")
                .map { $0.trimmingCharacters(in: .whitespaces) }
            if cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { "-:".contains($0) } }) { return nil }
            return cells.map(StreamingMarkdown.inline)
        }
    }
}

/// Markdown that arrives a few characters at a time.
///
/// Each complete line is classified once. Blocks that are finished are frozen
/// and never parsed again; only the block still being written is re-parsed
/// as text arrives, and an unfinished line is shown as part of it, with
/// unclosed `**` and backticks balanced so markers never flash on screen.
/// Cost per update is the size of the last block, not of the whole reply.
public struct StreamingMarkdown: Sendable, Equatable {
    /// Finished blocks.
    public private(set) var closed: [MarkdownBlock] = []
    /// The blocks still being written, including any unfinished last line.
    /// Usually one; IDs match what they'll have once finished, so nothing
    /// flickers when they freeze.
    public private(set) var tail: [MarkdownBlock] = []

    private var open: MarkdownBlock?
    private var partial = ""
    private var nextID = 0

    public init() {}

    public init(finished source: String) {
        append(source)
        finish()
    }

    public var blocks: [MarkdownBlock] { closed + tail }
    public var isEmpty: Bool { closed.isEmpty && tail.isEmpty }

    public mutating func append(_ text: String) {
        guard !text.isEmpty else { return }
        partial += text
        while let newline = partial.firstIndex(of: "\n") {
            let line = String(partial[..<newline])
            partial = String(partial[partial.index(after: newline)...])
            take(line)
        }
        refreshTail()
    }

    /// The reply is complete: close whatever is still open.
    public mutating func finish() {
        if !partial.isEmpty {
            take(partial)
            partial = ""
        }
        close()
        tail = []
    }

    // MARK: Lines

    private mutating func take(_ line: String) {
        // Inside a code fence, everything is code until the closing fence.
        if case .code = open?.kind {
            if Self.isFence(line.trimmingCharacters(in: .whitespaces)) {
                close()
            } else {
                open!.source += (open!.source.isEmpty ? "" : "\n") + line
            }
            return
        }

        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let indent = line.prefix { $0 == " " || $0 == "\t" }.count / 2

        if Self.isFence(trimmed) {
            close()
            open = block(.code(language: String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)), "")
        } else if trimmed.isEmpty {
            close()
        } else if let level = Self.headingLevel(trimmed) {
            close()
            closed.append(block(.heading(level: level), String(trimmed.dropFirst(level + 1))))
        } else if Self.isRule(trimmed) {
            close()
            closed.append(block(.rule, ""))
        } else if trimmed.hasPrefix("|") {
            if case .table = open?.kind {
                open!.source += "\n" + trimmed
            } else {
                close()
                open = block(.table, trimmed)
            }
        } else if let rest = Self.bullet(trimmed) {
            close()
            open = block(.bullet(indent: indent), rest)
        } else if let (number, rest) = Self.ordered(trimmed) {
            close()
            open = block(.ordered(indent: indent, number: number), rest)
        } else if trimmed.hasPrefix(">") {
            let rest = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            if case .quote = open?.kind {
                open!.source += "\n" + rest
            } else {
                close()
                open = block(.quote, rest)
            }
        } else if open != nil, open?.kind != .table {
            // A continuation of the paragraph, list item or quote.
            open!.source += "\n" + trimmed
        } else {
            close()
            open = block(.paragraph, trimmed)
        }
    }

    private mutating func close() {
        guard var block = open else { return }
        block.inline = Self.inline(block.source)
        closed.append(block)
        open = nil
    }

    private mutating func block(_ kind: MarkdownBlock.Kind, _ source: String) -> MarkdownBlock {
        defer { nextID += 1 }
        let inline = kind == .rule ? AttributedString() : Self.inline(source)
        return MarkdownBlock(id: nextID, kind: kind, source: source, inline: inline)
    }

    /// What's on screen for the unfinished part: the open block plus the
    /// line still arriving, worked out on a copy so nothing is committed.
    private mutating func refreshTail() {
        var preview = self
        preview.partial = ""
        preview.tail = []
        if !partial.isEmpty { preview.take(Self.balanced(partial)) }
        var blocks = Array(preview.closed[closed.count...])
        if var open = preview.open {
            if case .code = open.kind {} else { open.inline = Self.inline(Self.balanced(open.source)) }
            blocks.append(open)
        }
        tail = blocks
    }

    // MARK: Syntax

    nonisolated static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    /// Drops an unclosed `**` or backtick at the end of streaming text.
    static func balanced(_ text: String) -> String {
        var text = text
        if text.components(separatedBy: "**").count % 2 == 0, let range = text.range(of: "**", options: .backwards) {
            text.removeSubrange(range)
        }
        if text.filter({ $0 == "`" }).count % 2 == 1, let index = text.lastIndex(of: "`") {
            text.remove(at: index)
        }
        return text
    }

    /// Code fences: ``` or ~~~.
    private static func isFence(_ line: String) -> Bool {
        line.hasPrefix("```") || line.hasPrefix("~~~")
    }

    private static func headingLevel(_ line: String) -> Int? {
        let hashes = line.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
        return hashes
    }

    private static func isRule(_ line: String) -> Bool {
        let compact = line.replacingOccurrences(of: " ", with: "")
        return compact.count >= 3 && (Set(compact) == ["-"] || Set(compact) == ["*"] || Set(compact) == ["_"])
    }

    private static func bullet(_ line: String) -> String? {
        for marker in ["- ", "* ", "+ ", "• "] where line.hasPrefix(marker) {
            return String(line.dropFirst(marker.count))
        }
        return nil
    }

    private static func ordered(_ line: String) -> (String, String)? {
        let digits = line.prefix { $0.isNumber }
        guard !digits.isEmpty, digits.count <= 3 else { return nil }
        let rest = line.dropFirst(digits.count)
        guard let mark = rest.first, mark == "." || mark == ")", rest.dropFirst().first == " " else { return nil }
        return (String(digits), String(rest.dropFirst(2)))
    }
}
