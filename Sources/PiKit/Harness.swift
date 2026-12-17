import Foundation

/// A running agent program a chat talks to.
///
/// Every harness speaks Pi's RPC shape to the chat: commands go in as Pi
/// commands, and what comes back is parsed into `PiEvent`s. Pi needs no
/// translation; other harnesses translate both ways in their adapter, so
/// the chat and the UI never know which harness they're on.
public protocol AgentProcess: AnyObject, Sendable {
    /// Fires when records are waiting; `drain()` takes them.
    var signals: AsyncStream<Void> { get }
    func drain() -> [PiEvent]
    func send(_ command: [String: Any])
    func shutdown()
}

extension PiProcess: AgentProcess {}

/// The agent programs Reins can drive. Each runs the person's own install,
/// with its own sign-in, tools, skills and settings.
public enum Harness: String, Codable, CaseIterable, Sendable, Identifiable {
    case pi
    case claudeCode = "claude-code"

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .pi: "Pi"
        case .claudeCode: "Claude Code"
        }
    }

    /// The program's file name.
    var executableName: String {
        switch self {
        case .pi: "pi"
        case .claudeCode: "claude"
        }
    }

    /// Where the program is, looked up once per launch.
    public var executable: URL? { Self.located[self] ?? nil }

    public var isInstalled: Bool { executable != nil }

    /// Installed harnesses, in menu order.
    public static var installed: [Harness] { allCases.filter(\.isInstalled) }

    private static let located: [Harness: URL?] = Dictionary(uniqueKeysWithValues: allCases.map { ($0, locate($0.executableName)) })

    /// Apps opened from Finder don't get the shell's PATH, so look in the
    /// usual install places first.
    static func locate(_ name: String, override: String = "") -> URL? {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser.path
        let environment = ProcessInfo.processInfo.environment
        var candidates = [
            override.isEmpty ? nil : (override as NSString).expandingTildeInPath,
            name == "pi" ? environment["PI_BIN"] : nil,
            "\(home)/.local/bin/\(name)",
            name == "pi" ? "\(home)/.pi/agent/bin/pi" : nil,
            name == "claude" ? "\(home)/.claude/local/claude" : nil,
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
        ].compactMap { $0 }
        candidates += (environment["PATH"] ?? "").split(separator: ":").map { "\($0)/\(name)" }
        return candidates.first(where: fileManager.isExecutableFile(atPath:)).map(URL.init(fileURLWithPath:))
    }

    @MainActor
    public var catalog: HarnessCatalog {
        switch self {
        case .pi: .pi
        case .claudeCode: .claudeCode
        }
    }

    /// Starts the program for one chat.
    func launch(_ options: PiProcess.Options) throws -> AgentProcess {
        switch self {
        case .pi: try PiProcess(options: options)
        case .claudeCode: try ClaudeCodeProcess(options: options)
        }
    }

    /// A saved chat's messages, read straight from the harness's own file.
    func history(at path: String) -> [HistoryMessage] {
        switch self {
        case .pi: SessionFile.history(at: path)
        case .claudeCode: ClaudeCodeProcess.history(at: path)
        }
    }
}
