import PiKit
import SwiftUI
import UniformTypeIdentifiers
import AppKit
@testable import ReinsCore

/// What the agent did between pieces of its reply: thinking and tool calls.
///
/// While it works: a "Working" line with an amber dot, a running clock and
/// what it's doing now, then an outline. Each thought is one line named by
/// its first sentence, and the tools it led to hang beneath it on a faint
/// guide, with what each found on the right. When the run is over it all
/// folds into one plain line saying what was done; click it to see the
/// outline again. No boxes anywhere: hovering only brightens text.
struct WorkGroupView: View, Equatable {
    @Environment(AppModel.self) private var model
    let message: ChatMessage
    let isLive: Bool
    /// What was asked, and what the agent said right after: what the
    /// outcome line is written from.
    var question = ""
    /// Nil while the text after the run is still being written.
    var after: String? = ""
    var models: [PiModel] = []

    nonisolated static func == (a: WorkGroupView, b: WorkGroupView) -> Bool {
        a.message.id == b.message.id && a.message.revision == b.message.revision && a.isLive == b.isLive
            && a.after == b.after && a.models.count == b.models.count
    }

    @ViewState private var expanded = false
    /// Thoughts shown while a run is live; earlier ones fold into a count.
    private static let liveGroups = 3
    @ViewState private var open: Set<String> = []

    /// Only the newest thought of a live run can still be thinking. Pi's
    /// "thinking ended" can arrive after the reply's text has started, so an
    /// earlier thought may still say it's running; it isn't.
    private var steps: [WorkStep] {
        var list = message.steps
        for index in list.indices where list[index].kind == .thinking && list[index].status == .running {
            if !isLive || index != list.count - 1 { list[index].status = .done }
        }
        return list
    }

    /// What the run was for, once written; until then its last thought;
    /// failing that, what it did.
    private func outcome(_ steps: [WorkStep]) -> String {
        if let key = RunOutcomes.key(for: steps), let line = RunOutcomes.shared.line(for: key) { return line }
        if let thought = steps.last(where: { $0.kind == .thinking && !$0.text.isEmpty }) { return StepText.gist(thought.text) }
        return StepText.summary(steps)
    }

    private func requestOutcome(_ steps: [WorkStep]) {
        guard !isLive, let after, steps.contains(where: { $0.kind != .thinking }) else { return }
        RunOutcomes.shared.request(steps: steps, question: question, after: after, models: models,
                                   executable: model.preferences.executablePath)
    }

    var body: some View {
        let steps = steps
        // Only thinking, no tools: nothing to fold. The thoughts show as they
        // are (each opens to its full text) instead of a fold line that just
        // repeats the first one.
        if !isLive, !steps.contains(where: { $0.kind != .thinking }) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(StepGroup.make(steps)) { group in
                    GroupView(group: group, open: $open)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            folded(steps)
        }
    }

    private func folded(_ steps: [WorkStep]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if isLive {
                LiveHeader(steps: steps)
                    .padding(.bottom, 6)
            } else {
                FoldedLine(steps: steps, touched: TouchedItem.cached(message), label: outcome(steps), expanded: expanded) {
                    withAnimation(.snappy(duration: 0.18)) { expanded.toggle() }
                }
                .onAppear { requestOutcome(steps) }
                .onChange(of: after) { _, _ in requestOutcome(steps) }
            }
            if isLive || expanded {
                let all = StepGroup.make(steps)
                // While working, only the latest few thoughts and their tools:
                // the block stops growing, so it doesn't keep shoving the chat.
                let shown = isLive && all.count > Self.liveGroups ? Array(all.suffix(Self.liveGroups)) : all
                let hidden = all.count - shown.count
                VStack(alignment: .leading, spacing: 14) {
                    if hidden > 0 {
                        let hiddenSteps = all.prefix(hidden).reduce(0) { $0 + ($1.thought == nil ? 0 : 1) + $1.tools.count }
                        Text(hiddenSteps == 1 ? "1 earlier step" : "\(hiddenSteps) earlier steps")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.leading, 24)
                    }
                    ForEach(shown) { group in
                        GroupView(group: group, open: $open)
                            .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: steps.count)
                // Opening tools hang straight from the fold or Working line,
                // the way later tools hang from their thought.
                .padding(.top, shown.first?.thought == nil && hidden == 0 ? 4 : (isLive ? 0 : 10))
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A thought and the tools it led to. Tools before any thought form a group
/// with no thought of its own, which hangs from the fold or Working line.
struct StepGroup: Identifiable {
    var thought: WorkStep?
    var tools: [WorkStep] = []
    var id: String { thought?.id ?? tools.first?.id ?? "empty" }

    static func make(_ steps: [WorkStep]) -> [StepGroup] {
        var groups: [StepGroup] = []
        for step in steps {
            if step.kind == .thinking {
                groups.append(StepGroup(thought: step))
            } else if groups.isEmpty {
                groups.append(StepGroup(tools: [step]))
            } else {
                groups[groups.count - 1].tools.append(step)
            }
        }
        return groups
    }
}

// MARK: Live header

private struct LiveHeader: View {
    let steps: [WorkStep]

    private var started: Date? { steps.compactMap(\.startedAt).min() }
    private var now: String {
        guard let step = steps.last(where: { $0.status == .running }) ?? steps.last else { return "Starting" }
        if step.status != .running { return "Thinking" }
        let (verb, target) = StepText.describe(step)
        guard case .tool(let name) = step.kind else { return verb }
        // "Running curl", "Reading NousResearch.swift": the verb and the first word it acts on.
        let object = name == "bash" ? (target.split(separator: " ").first.map(String.init) ?? "") : target
        return object.isEmpty ? verb : "\(verb) \(object)"
    }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Theme.live)
                .frame(width: 7, height: 7)
                .background(Circle().fill(Theme.live.opacity(0.18)).frame(width: 15, height: 15))
                .frame(width: 16)
            Text("Working")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.ink)
            if let started {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(StepText.seconds(max(0, context.date.timeIntervalSince(started))))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(Theme.tertiary)
                }
            }
            Text("·").foregroundStyle(Theme.tertiary)
            Text(now)
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(height: 26)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Folded

/// One plain line once the reply is done: what was done, and how long.
private struct FoldedLine: View {
    let steps: [WorkStep]
    /// What the run touched, worked out once per change to its steps.
    let touched: [TouchedItem]
    /// What the run came to: "Found HW11: 13 questions, 37 points".
    let label: String
    let expanded: Bool
    let toggle: () -> Void
    @ViewState private var hovered = false

    var body: some View {
        let failed = steps.contains { $0.status == .failed }
        Button(action: toggle) {
            HStack(spacing: 8) {
                // A finished run: a check, or a mark if a step failed.
                Image(systemName: failed ? "exclamationmark.circle" : "checkmark.circle")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(failed ? Theme.danger.opacity(0.85) : Theme.secondary)
                    .frame(width: 16)
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(hovered ? Theme.ink : Theme.body.opacity(0.85))
                    .lineLimit(1)
                    .help(StepText.summary(steps))
                    .contentTransition(.opacity)
                    .animation(.easeOut(duration: 0.25), value: label)
                if !touched.isEmpty {
                    TouchedIcons(items: touched)
                        .padding(.leading, 2)
                }
                if let time = StepText.totalTime(steps) {
                    Text(time)
                        .font(.system(size: 12.5))
                        .monospacedDigit()
                        .foregroundStyle(Theme.tertiary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(hovered ? Theme.secondary : Theme.tertiary)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
            }
            .frame(height: 26)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.12), value: hovered)
        .accessibilityHint(expanded ? "Hides the steps" : "Shows the steps")
    }
}

// MARK: Outline

private struct GroupView: View {
    let group: StepGroup
    @Binding var open: Set<String>

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let thought = group.thought {
                ThoughtLine(step: thought, isOpen: open.contains(thought.id)) { flip(thought.id) }
            }
            if !group.tools.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(group.tools) { tool in
                        ToolLine(step: tool, isOpen: open.contains(tool.id), guided: true) { flip(tool.id) }
                    }
                }
                // Tools before any thought belong to the line above the
                // outline (the fold or Working line), so they're indented and
                // guided like any others.
                .padding(.leading, 22)
                .padding(.top, group.thought == nil ? 0 : 5)
            }
        }
    }

    private func flip(_ id: String) {
        withAnimation(.snappy(duration: 0.18)) {
            if open.contains(id) { open.remove(id) } else { open.insert(id) }
        }
    }
}

/// A thought, named by its first sentence. While it's under way the words
/// stream in grey beneath; click a finished one to read all of it.
private struct ThoughtLine: View {
    let step: WorkStep
    let isOpen: Bool
    let toggle: () -> Void
    @ViewState private var hovered = false

    private var running: Bool { step.status == .running }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 8) {
                    ZStack {
                        if running { Spinner() } else {
                            Image(systemName: "sparkle")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.tertiary)
                        }
                    }
                    .frame(width: 16)
                    Text(running ? "Thinking" : StepText.gist(step.text))
                        .font(.system(size: 13, weight: running ? .semibold : .regular))
                        .foregroundStyle(running ? Theme.ink : (hovered ? Theme.ink : Theme.secondary))
                        .lineLimit(1)
                        .modifier(Pulse(active: running))
                    Spacer(minLength: 8)
                    if let duration = step.duration, !running, duration >= 0.95 {
                        Text(StepText.seconds(duration))
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(Theme.tertiary.opacity(0.8))
                    }
                }
                .frame(height: 24)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(running || StepText.afterGist(step.text).isEmpty)
            .onHover { hovered = $0 }

            if running, !step.text.isEmpty {
                ThinkingStream(text: step.text)
                    .padding(.leading, 24)
                    .padding(.top, 2)
            } else if isOpen, !StepText.afterGist(step.text).isEmpty {
                // The title already says the first sentence; the rest follows.
                Text(StepText.markdown(StepText.afterGist(step.text)))
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.tertiary)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 24)
                    .padding(.top, 2)
                    .padding(.bottom, 4)
            }
        }
    }
}

/// Thinking as it arrives, in a steady window about five lines tall that
/// shows the newest lines. It doesn't scroll by itself, so scrolling the
/// chat over it isn't caught; the whole thought opens once it's done.
private struct ThinkingStream: View {
    let text: String
    @ViewState private var contentHeight: CGFloat = 20

    var body: some View {
        Text(StepText.markdown(text.trimmingCharacters(in: .whitespacesAndNewlines)))
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.secondary.opacity(0.85))
            .lineSpacing(3.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 2)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            // A steady window: open at full height and stay that size, with
            // text flowing up inside it. Short thinking sits at the top.
            .frame(height: 96, alignment: contentHeight > 96 ? .bottom : .top)
            .clipped()
        // Earlier lines fade out at the top instead of being cut.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(contentHeight > 96 ? 0.25 : 1), .black], startPoint: .top, endPoint: .bottom).frame(height: 22)
                Color.black
            }
        }
    }
}

/// What a tool returned: the first lines, then the rest on request. Not a
/// scroll area, so it never catches the chat's scrolling.
private struct ToolOutput: View {
    let text: String
    let failed: Bool
    @ViewState private var showAll = false
    private static let preview = 30

    var body: some View {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let long = lines.count > Self.preview
        VStack(alignment: .leading, spacing: 6) {
            Text(long && !showAll ? lines.prefix(Self.preview).joined(separator: "\n") : text)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(failed ? Theme.danger : Theme.tertiary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            if long {
                Button {
                    withAnimation(.snappy(duration: 0.18)) { showAll.toggle() }
                } label: {
                    Label(showAll ? "Show less" : "Show all \(lines.count) lines",
                          systemImage: showAll ? "chevron.up" : "chevron.down")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .hoverHighlight(radius: Radius.mark)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One tool call: icon, verb, what it touched, and what it found.
private struct ToolLine: View {
    let step: WorkStep
    let isOpen: Bool
    /// Hangs from its thought's guide line.
    var guided = false
    let toggle: () -> Void
    @ViewState private var hovered = false

    private var running: Bool { step.status == .running }
    private var failed: Bool { step.status == .failed }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 8) {
                    ZStack {
                        if running { Spinner(size: 11) } else {
                            Image(systemName: StepText.icon(step))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(failed ? Theme.danger : Theme.tertiary)
                        }
                    }
                    .frame(width: 14)
                    let (verb, target) = StepText.describe(step)
                    Text(verb)
                        .font(.system(size: 12.5))
                        .foregroundStyle(running || hovered ? Theme.ink : Theme.secondary)
                    if !target.isEmpty {
                        Text(target)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(Theme.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 8)
                    if running, let started = step.startedAt {
                        // How long it's been going, ticking each second.
                        TimelineView(.periodic(from: started, by: 1)) { context in
                            Text(StepText.seconds(max(0, context.date.timeIntervalSince(started))))
                                .font(.system(size: 11.5))
                                .monospacedDigit()
                                .foregroundStyle(Theme.secondary)
                        }
                    } else {
                        Text(meta)
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(failed ? Theme.danger.opacity(0.85) : Theme.tertiary.opacity(0.8))
                    }
                }
                .frame(height: 24)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .onHover { hovered = $0 }

            if isOpen { detail.padding(.leading, 22).padding(.top, 2).padding(.bottom, 8) }
        }
        .background(alignment: .topLeading) {
            if guided {
                GuideSegment(curved: running)
                    .stroke(Theme.ink.opacity(running ? 0.16 : 0.08), lineWidth: 1)
                    .frame(width: 13)
                    .offset(x: -16)
            }
        }
    }

    private var meta: String {
        if running { return "" }
        if failed { return "Failed" }
        let summary = StepText.resultSummary(step)
        let time = step.duration.map { $0 >= 0.95 ? StepText.seconds($0) : "" } ?? ""
        return [summary, time].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder private var detail: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let input = StepText.input(step) {
                Text(input)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .textSelection(.enabled)
                    .lineLimit(8)
            }
            if !step.text.isEmpty {
                // No scroll area of its own (it would catch the chat's
                // scrolling): the first lines, and the rest on request.
                ToolOutput(text: step.text, failed: failed)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.code, in: .rect(cornerRadius: Radius.control, style: .continuous))
    }
}

/// One row's piece of a thought's guide line: straight past finished tools,
/// curving into the one under way so the eye lands on it.
private struct GuideSegment: Shape {
    let curved: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0.5, y: 0))
        if curved {
            let mid: CGFloat = 12
            path.addLine(to: CGPoint(x: 0.5, y: mid - 6))
            path.addQuadCurve(to: CGPoint(x: 6.5, y: mid), control: CGPoint(x: 0.5, y: mid))
            path.addLine(to: CGPoint(x: rect.maxX, y: mid))
        } else {
            path.addLine(to: CGPoint(x: 0.5, y: rect.maxY))
        }
        return path
    }
}

/// A small amber ring that turns while a step is under way.
private struct Spinner: View {
    var size: CGFloat = 12
    @ViewState private var turning = false

    var body: some View {
        ZStack {
            Circle().stroke(Theme.live.opacity(0.22), lineWidth: 1.6)
            Circle().trim(from: 0, to: 0.28)
                .stroke(Theme.live, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .rotationEffect(.degrees(turning ? 360 : 0))
        }
        .frame(width: size, height: size)
        .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: turning)
        .onAppear { turning = true }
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

    /// A thought named by its first sentence.
    static func gist(_ text: String) -> String {
        // The title is plain: markdown markers go, their words stay.
        let opening = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "\n").first.map(String.init) ?? ""
        let unmarked = opening.replacingOccurrences(of: "^(#{1,6}|[-*+]|\\d+[.)])\\s+", with: "", options: .regularExpression)
        let trimmed = String(markdown(unmarked).characters).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Thought" }
        let firstLine = trimmed.split(separator: "\n").first.map(String.init) ?? trimmed
        if let end = firstLine.range(of: ". ") { return String(firstLine[..<end.lowerBound]) + "." }
        return firstLine
    }

    /// A thought's text without the sentence its title already shows.
    static func afterGist(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstLine = trimmed.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? trimmed
        // The title is the first sentence of the first line, or the whole line.
        if let end = firstLine.range(of: ". ") {
            let rest = trimmed[end.upperBound...]
            return String(rest).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return String(trimmed.dropFirst(firstLine.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Inline markdown (bold, italics, `code`, links) with line breaks kept.
    /// An unclosed `**` or backtick at the end of streaming text is dropped
    /// so markers never flash on screen.
    static func markdown(_ text: String) -> AttributedString {
        var text = text
        if text.components(separatedBy: "**").count % 2 == 0, let range = text.range(of: "**", options: .backwards) {
            text.removeSubrange(range)
        }
        if text.filter({ $0 == "`" }).count % 2 == 1, let index = text.lastIndex(of: "`") {
            text.remove(at: index)
        }
        return (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    /// The folded line: what was done, written from the steps.
    /// "Read 2 files, searched the code and ran 3 commands".
    static func summary(_ steps: [WorkStep]) -> String {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for step in steps {
            guard case .tool(let name) = step.kind else { continue }
            let tool = name.lowercased()
            let key: String
            switch tool {
            case "read": key = "read"
            case "write", "edit": key = "edit"
            case "bash": key = "bash"
            case "grep", "find", "ls": key = "search"
            default:
                if tool.contains("web") || tool.contains("fetch") || tool.contains("browser") || tool.contains("aside") || tool.contains("search") {
                    key = "web"
                } else { key = "other" }
            }
            if counts[key] == nil { order.append(key) }
            counts[key, default: 0] += 1
        }
        let parts: [String] = order.map { key in
            let n = counts[key] ?? 0
            switch key {
            case "read": return n == 1 ? "read a file" : "read \(n) files"
            case "edit": return n == 1 ? "edited a file" : "edited \(n) files"
            case "bash": return n == 1 ? "ran a command" : "ran \(n) commands"
            case "search": return "searched the code"
            case "web": return "looked things up online"
            default: return n == 1 ? "used a tool" : "used \(n) tools"
            }
        }
        guard !parts.isEmpty else { return "Thought it through" }
        var sentence = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        sentence = sentence.prefix(1).uppercased() + sentence.dropFirst()
        return sentence
    }

    /// How long the whole run took, when Pi said.
    static func totalTime(_ steps: [WorkStep]) -> String? {
        let total = steps.compactMap(\.duration).reduce(0, +)
        return total >= 0.95 ? seconds(total) : nil
    }

    static func seconds(_ value: TimeInterval) -> String {
        value < 60 ? "\(Int(value.rounded()))s" : "\(Int(value / 60))m \(Int(value.truncatingRemainder(dividingBy: 60)))s"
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

// MARK: What a run touched

/// Something a run worked on, shown as a small icon on its fold line.
enum TouchedItem: Hashable {
    case file(String)
    case app(String)
    case web(String)
    case symbol(String, help: String)

    var help: String {
        switch self {
        case .file(let path): (path as NSString).abbreviatingWithTildeInPath
        case .app(let path): ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        case .web(let host): host
        case .symbol(_, let help): help
        }
    }

    private nonisolated(unsafe) static var cache: [String: [TouchedItem]] = [:]

    /// The run's items, worked out once per change to its steps rather
    /// than on every redraw.
    static func cached(_ message: ChatMessage) -> [TouchedItem] {
        let key = "\(message.id)#\(message.revision)"
        if let items = cache[key] { return items }
        if cache.count > 2000 { cache.removeAll() }
        let items = from(message.steps)
        cache[key] = items
        return items
    }

    /// Files, programs, sites and tools from a run's steps, first seen first.
    static func from(_ steps: [WorkStep]) -> [TouchedItem] {
        var items: [TouchedItem] = []
        func add(_ item: TouchedItem) { if !items.contains(item) { items.append(item) } }
        for step in steps {
            guard case .tool(let name) = step.kind else { continue }
            let args = step.arguments
            for value in args.values { for host in hosts(in: value) { add(.web(host)) } }
            switch name {
            case "read", "write", "edit", "ls":
                if let path = args["path"], !path.isEmpty { add(.file((path as NSString).expandingTildeInPath)) }
            case "grep", "find":
                add(.symbol("magnifyingglass", help: "Searched files"))
            case "bash":
                let program = Self.program(in: args["command"] ?? "")
                if let app = Self.app(named: program) { add(.app(app)) }
                else if !program.isEmpty { add(.symbol("terminal", help: program)) }
            default:
                if name.hasPrefix("mcp__") {
                    let server = name.dropFirst(5).components(separatedBy: "__").first ?? name
                    add(.symbol("puzzlepiece.extension", help: server))
                } else {
                    add(.symbol("wrench.and.screwdriver", help: name))
                }
            }
        }
        return items
    }

    /// The program a shell command runs, past any `cd … &&` and env settings.
    private static func program(in command: String) -> String {
        let parts = command.components(separatedBy: CharacterSet(charactersIn: "&|;"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("cd ") }
        guard let first = parts.first else { return "" }
        let words = first.split(separator: " ").drop { $0.contains("=") }
        return words.first.map { ($0.description as NSString).lastPathComponent } ?? ""
    }

    private nonisolated(unsafe) static var appCache: [String: String?] = [:]

    /// A Mac app with the program's name, like `aside` → Aside.app.
    private static func app(named program: String) -> String? {
        guard !program.isEmpty else { return nil }
        if let cached = appCache[program] { return cached }
        let found = ["/Applications", "/System/Applications", NSHomeDirectory() + "/Applications"].lazy
            .compactMap { folder -> String? in
                let items = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
                return items.first { ($0 as NSString).deletingPathExtension.lowercased() == program.lowercased() && $0.hasSuffix(".app") }
                    .map { folder + "/" + $0 }
            }.first
        appCache[program] = found
        return found
    }

    private static func hosts(in text: String) -> [String] {
        guard text.contains("http") else { return [] }
        let pattern = #"https?://([A-Za-z0-9.-]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }
    }
}

/// Up to five icons, overlapping a little, then "+N".
struct TouchedIcons: View {
    let items: [TouchedItem]
    private static let shown = 5

    var body: some View {
        HStack(spacing: -3) {
            ForEach(Array(items.prefix(Self.shown).enumerated()), id: \.element) { index, item in
                TouchedIcon(item: item)
                    .zIndex(Double(Self.shown - index))
            }
            if items.count > Self.shown {
                Text("+\(items.count - Self.shown)")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.tertiary)
                    .padding(.leading, 6)
            }
        }
        .help(items.map(\.help).joined(separator: "\n"))
    }
}

private struct TouchedIcon: View {
    let item: TouchedItem
    private nonisolated(unsafe) static var iconCache: [String: NSImage] = [:]

    var body: some View {
        // Bare icons, no badge: files and apps as Finder draws them,
        // everything else as a plain symbol.
        Group {
            switch item {
            case .file(let path):
                Image(nsImage: Self.icon(path))
                    .resizable().interpolation(.high)
                    .frame(width: 16, height: 16)
            case .app(let path):
                Image(nsImage: Self.icon(path))
                    .resizable().interpolation(.high)
                    .frame(width: 17, height: 17)
            case .web:
                Image(systemName: "globe")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondary)
            case .symbol(let name, _):
                Image(systemName: name)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .frame(width: 17, height: 17)
    }

    /// Finder's icon for a file or app; for a file that's gone, its type's.
    private static func icon(_ path: String) -> NSImage {
        if let cached = iconCache[path] { return cached }
        let image: NSImage
        if FileManager.default.fileExists(atPath: path) {
            image = NSWorkspace.shared.icon(forFile: path)
        } else {
            let type = UTType(filenameExtension: (path as NSString).pathExtension) ?? .data
            image = NSWorkspace.shared.icon(for: type)
        }
        iconCache[path] = image
        return image
    }
}
