import Foundation
import PiKit

/// One line saying what a stretch of the agent's work found or achieved,
/// for its fold line: "Found HW11: 13 questions, 37 points", rather than
/// "Ran 5 commands".
///
/// A fast, cheap model the person already has writes it once the run is
/// over, from the question, the steps and what the agent said next. Lines
/// are saved, so each run is written once, even across launches; old chats
/// get theirs the first time their runs come on screen.
@MainActor
@Observable
final class RunOutcomes {
    static let shared = RunOutcomes()

    private(set) var lines: [String: String] = [:]
    @ObservationIgnored private var inFlight: Set<String> = []
    @ObservationIgnored private var waiting: [(key: String, job: () async -> String?)] = []
    @ObservationIgnored private var running = 0
    private static let concurrent = 2

    private static var file: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Reins/run-outcomes.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.file),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            lines = saved
        }
    }

    /// Identifies a run by its tool calls, whose ids Pi keeps stable.
    nonisolated static func key(for steps: [WorkStep]) -> String? {
        let tools = steps.filter { $0.kind != .thinking }
        guard let first = tools.first else { return nil }
        return "\(first.id)#\(tools.count)"
    }

    func line(for key: String) -> String? { lines[key] }

    /// Asks for a run's line if it doesn't have one yet.
    func request(steps: [WorkStep], question: String, after: String, models: [PiModel], executable: String) {
        guard let key = Self.key(for: steps), lines[key] == nil, !inFlight.contains(key),
              let model = Self.writer(from: models)
        else { return }
        inFlight.insert(key)
        let prompt = Self.prompt(steps: steps, question: question, after: after)
        waiting.append((key, { await Self.write(prompt: prompt, model: model, executable: executable) }))
        pump()
    }

    private func pump() {
        while running < Self.concurrent, !waiting.isEmpty {
            let next = waiting.removeFirst()
            running += 1
            Task {
                let line = await next.job()
                running -= 1
                inFlight.remove(next.key)
                if let line, !line.isEmpty {
                    lines[next.key] = line
                    save()
                }
                pump()
            }
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(lines) else { return }
        try? FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: Self.file, options: .atomic)
    }

    // MARK: Writing

    /// The quickest, cheapest model on hand: a Flash, Haiku or Mini, by price.
    nonisolated static func writer(from models: [PiModel]) -> PiModel? {
        let fast = ["flash", "haiku", "mini", "nano", "lite"]
        let usable = models.filter { !$0.modelID.lowercased().contains("batch") && !$0.modelID.hasPrefix("~") }
        let candidates = usable.filter { model in fast.contains { model.modelID.lowercased().contains($0) || model.name.lowercased().contains($0) } }
        return candidates.min { ($0.costOutput ?? 999) < ($1.costOutput ?? 999) }
    }

    nonisolated static func prompt(steps: [WorkStep], question: String, after: String) -> String {
        func clip(_ text: String, _ limit: Int) -> String {
            let flat = text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
            return flat.count > limit ? String(flat.prefix(limit)) + "…" : flat
        }
        var lines: [String] = []
        for step in steps.prefix(30) {
            switch step.kind {
            case .thinking:
                lines.append("- thought: " + clip(step.text, 220))
            case .tool(let name):
                let input = step.arguments["command"] ?? step.arguments["path"] ?? step.arguments["pattern"]
                    ?? step.arguments.values.sorted { $0.count < $1.count }.first ?? ""
                let failed = step.status == .failed ? " (failed)" : ""
                lines.append("- \(name) \(clip(input, 160))\(failed) → \(clip(step.text, 220))")
            }
        }
        return """
        The person asked: \(clip(question, 300))

        An AI agent then did this, in order:
        \(lines.joined(separator: "\n"))

        Right after, it said: \(clip(after, 300))

        Write the outcome of this stretch of work as one line of at most 9 words: what the work itself found, learned, made or changed. It sits just above what the agent said, so don't repeat or describe that. Past tense, start with a verb, be specific (names, numbers). No period, no quotes, no preamble.
        """
    }

    nonisolated static func write(prompt: String, model: PiModel, executable: String) async -> String? {
        guard let pi = PiProcess.locate(override: executable) else { return nil }
        let process = Process()
        process.executableURL = pi
        process.arguments = [
            "-p", "--no-session", "--no-tools", "--no-extensions", "--no-mcp", "--no-skills",
            "--no-prompt-templates", "--no-themes", "--no-context-files",
            "--model", model.id, "--thinking", "off",
            "--system-prompt", "You write one short, specific line. Nothing else.",
            prompt,
        ]
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        process.standardInput = FileHandle.nullDevice
        return await withCheckedContinuation { continuation in
            process.terminationHandler = { process in
                let data = output.fileHandleForReading.readDataToEndOfFile()
                guard process.terminationStatus == 0 else { return continuation.resume(returning: nil) }
                let text = String(decoding: data, as: UTF8.self)
                    .split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
                    .last { !$0.isEmpty } ?? ""
                let line = text.trimmingCharacters(in: CharacterSet(charactersIn: "\"'`.* "))
                continuation.resume(returning: line.count > 90 ? String(line.prefix(90)) + "…" : line)
            }
            do { try process.run() } catch { continuation.resume(returning: nil) }
        }
    }
}
