import PiKit
import SwiftUI
@testable import ReinsCore

/// What the agent did between pieces of its reply: thinking and tool calls.
///
/// While it works, each step is one quiet line: an icon for the kind of
/// step, a verb and what it touched, with the step under way pulsing and
/// thinking streaming in grey beneath it. When the run is over the steps fold
/// into one line with an icon per step; click it to see them again, and
/// click any step to open what it saw.
struct WorkGroupView: View, Equatable {
    let message: ChatMessage
    let isLive: Bool

    nonisolated static func == (a: WorkGroupView, b: WorkGroupView) -> Bool {
        a.message.id == b.message.id && a.message.revision == b.message.revision && a.isLive == b.isLive
    }

    @ViewState private var expanded = false
    @ViewState private var openStep: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isLive {
                SummaryRow(steps: message.steps, expanded: expanded) {
                    withAnimation(.snappy(duration: 0.18)) { expanded.toggle() }
                }
            }
            if isLive || expanded {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(message.steps) { step in
                        StepRow(step: step, isOpen: openStep == step.id) {
                            withAnimation(.snappy(duration: 0.18)) { openStep = openStep == step.id ? nil : step.id }
                        }
                    }
                }
                .padding(.leading, isLive ? 0 : 10)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Summary

private struct SummaryRow: View {
    let steps: [WorkStep]
    let expanded: Bool
    let toggle: () -> Void

    private var tools: Int { steps.filter { $0.kind != .thinking }.count }
    private var thoughts: Int { steps.count - tools }
    private var failed: Int { steps.filter { $0.status == .failed }.count }

    private var label: String {
        let total = steps.compactMap(\.duration).reduce(0, +)
        let verb = tools == 0 ? "Thought" : "Worked"
        return total >= 1 ? "\(verb) for \(StepText.seconds(total))" : verb
    }

    private var counts: String {
        var parts: [String] = []
        if thoughts > 0 { parts.append(thoughts == 1 ? "1 thought" : "\(thoughts) thoughts") }
        if tools > 0 { parts.append(tools == 1 ? "1 tool" : "\(tools) tools") }
        if failed > 0 { parts.append("\(failed) failed") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 8) {
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                // One icon per step, so the shape of the work shows at a glance.
                HStack(spacing: 6) {
                    ForEach(steps.prefix(12)) { step in
                        Image(systemName: StepText.icon(step))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(step.status == .failed ? Theme.danger.opacity(0.8) : Theme.tertiary)
                    }
                    if steps.count > 12 {
                        Text("+\(steps.count - 12)").font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.tertiary)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
                Spacer(minLength: 8)
                Text(counts)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .hoverHighlight()
        .padding(.horizontal, -8)
        .accessibilityLabel("\(label), \(counts)")
        .accessibilityHint(expanded ? "Hides the steps" : "Shows the steps")
    }
}

// MARK: Step

private struct StepRow: View {
    let step: WorkStep
    let isOpen: Bool
    let toggle: () -> Void

    private var running: Bool { step.status == .running }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 9) {
                    ZStack {
                        if running {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: StepText.icon(step))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(step.status == .failed ? Theme.danger : Theme.tertiary)
                        }
                    }
                    .frame(width: 16)
                    title
                    if isOpen {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(Theme.tertiary)
                    }
                    Spacer(minLength: 8)
                    Text(meta)
                        .font(.system(size: 11.5))
                        .foregroundStyle(step.status == .failed ? Theme.danger.opacity(0.85) : Theme.tertiary)
                        .monospacedDigit()
                }
                .padding(.horizontal, 8)
                .frame(height: 28)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .hoverHighlight()
            .padding(.horizontal, -8)

            // Thinking streams in beneath its line while it's under way.
            if step.kind == .thinking, running, !step.text.isEmpty, !isOpen {
                Text(StepText.tail(step.text))
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.tertiary)
                    .lineSpacing(2)
                    .lineLimit(3)
                    .padding(.leading, 25)
                    .padding(.bottom, 6)
            }
            if isOpen { detail.padding(.leading, 25).padding(.bottom, 8) }
        }
    }

    @ViewBuilder private var title: some View {
        let (verb, target) = StepText.describe(step)
        HStack(spacing: 6) {
            Text(verb)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(step.kind == .thinking ? Theme.tertiary : Theme.secondary)
                .modifier(Pulse(active: running))
            if !target.isEmpty {
                Text(target)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private var meta: String {
        if step.status == .failed { return running ? "" : "Failed" }
        if running { return step.kind == .thinking ? "" : "Running" }
        if step.kind == .thinking { return "" }
        let summary = StepText.resultSummary(step)
        let time = step.duration.map { $0 >= 0.95 ? StepText.seconds($0) : "" } ?? ""
        return [summary, time].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder private var detail: some View {
        switch step.kind {
        case .thinking:
            Text(step.text)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.tertiary)
                .lineSpacing(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .tool:
            VStack(alignment: .leading, spacing: 8) {
                if let input = StepText.input(step) {
                    Text(input)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .textSelection(.enabled)
                        .lineLimit(8)
                }
                if !step.text.isEmpty {
                    ScrollView {
                        Text(step.text)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(step.status == .failed ? Theme.danger : Theme.tertiary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 220)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.code, in: .rect(cornerRadius: Radius.control, style: .continuous))
        }
    }
}

/// A slow fade for the step under way.
private struct Pulse: ViewModifier {
    let active: Bool
    @ViewState private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(active && dim ? 0.45 : 1)
            .animation(active ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .default, value: dim)
            .onAppear { if active { dim = true } }
            .onChange(of: active) { _, now in dim = now }
    }
}

// MARK: Words

/// How a step reads in a line: an icon, a verb, and what it touched.
enum StepText {
    static func icon(_ step: WorkStep) -> String {
        guard case .tool(let name) = step.kind else { return "sparkle" }
        let tool = name.lowercased()
        switch tool {
        case "read": return "doc.text"
        case "write": return "square.and.pencil"
        case "edit": return "pencil"
        case "bash": return "terminal"
        case "grep": return "text.magnifyingglass"
        case "find": return "magnifyingglass"
        case "ls": return "folder"
        default:
            if tool.contains("search") { return "magnifyingglass" }
            if tool.contains("web") || tool.contains("fetch") || tool.contains("browser") || tool.contains("aside") { return "globe" }
            if tool.hasPrefix("mcp__") { return "puzzlepiece.extension" }
            return "wrench.and.screwdriver"
        }
    }

    static func describe(_ step: WorkStep) -> (verb: String, target: String) {
        guard case .tool(let name) = step.kind else {
            if step.status == .running { return ("Thinking", "") }
            return (step.duration.map { $0 >= 1 ? "Thought for \(seconds($0))" : "Thought" } ?? "Thought", "")
        }
        let a = step.arguments
        let running = step.status == .running
        switch name {
        case "read": return (running ? "Reading" : "Read", file(a["path"]))
        case "write": return (running ? "Writing" : "Wrote", file(a["path"]))
        case "edit": return (running ? "Editing" : "Edited", file(a["path"]))
        case "bash": return (running ? "Running" : "Ran", firstLine(a["command"]))
        case "grep": return (running ? "Searching" : "Searched", quoted(a["pattern"]))
        case "find": return (running ? "Finding" : "Found", quoted(a["pattern"]))
        case "ls": return (running ? "Listing" : "Listed", file(a["path"]) .isEmpty ? "." : file(a["path"]))
        default:
            // MCP tools: "mcp__server__tool" reads as "server tool".
            var label = name
            if name.hasPrefix("mcp__") {
                let parts = name.dropFirst(5).components(separatedBy: "__")
                label = parts.map { $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: " · ")
            } else {
                label = name.replacingOccurrences(of: "_", with: " ")
            }
            label = label.prefix(1).uppercased() + label.dropFirst()
            let main = ["query", "command", "code", "url", "path", "name", "pattern", "prompt"].lazy.compactMap { a[$0] }.first
                ?? a.values.sorted { $0.count < $1.count }.first { !$0.isEmpty && $0.count < 120 }
            return (label, firstLine(main))
        }
    }

    /// What the call was given, for the opened view.
    static func input(_ step: WorkStep) -> String? {
        guard case .tool(let name) = step.kind, !step.arguments.isEmpty else { return nil }
        switch name {
        case "bash": return step.arguments["command"].map { "$ " + $0 }
        case "read", "write", "ls": return step.arguments["path"]
        default:
            return step.arguments.sorted { $0.key < $1.key }
                .filter { $0.key != "content" }
                .map { "\($0.key): \($0.value.count > 300 ? String($0.value.prefix(300)) + "…" : $0.value)" }
                .joined(separator: "\n")
        }
    }

    /// A few words on what came back, for the end of the line.
    static func resultSummary(_ step: WorkStep) -> String {
        guard case .tool(let name) = step.kind, !step.text.isEmpty else { return "" }
        let lines = step.text.split(separator: "\n", omittingEmptySubsequences: true).count
        switch name {
        case "read": return lines == 1 ? "1 line" : "\(lines) lines"
        case "grep", "find", "ls": return lines == 1 ? "1 result" : "\(lines) results"
        default: return ""
        }
    }

    static func seconds(_ value: TimeInterval) -> String {
        value < 60 ? "\(Int(value.rounded())) s" : "\(Int(value / 60)) min \(Int(value.truncatingRemainder(dividingBy: 60))) s"
    }

    /// The last few lines of thinking, while it's still coming in.
    static func tail(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 320 ? "…" + trimmed.suffix(320) : trimmed
    }

    private static func file(_ path: String?) -> String {
        guard let path, !path.isEmpty else { return "" }
        return (path as NSString).lastPathComponent
    }

    private static func firstLine(_ text: String?) -> String {
        guard let text else { return "" }
        let line = text.split(separator: "\n").first.map(String.init) ?? text
        return line.count > 90 ? String(line.prefix(90)) + "…" : line
    }

    private static func quoted(_ text: String?) -> String {
        guard let text, !text.isEmpty else { return "" }
        return "“\(firstLine(text))”"
    }
}
