import Foundation

/// One long-lived `pi --mode rpc` child process.
///
/// Commands go in as JSON lines on stdin. Records come back on stdout and are
/// delivered in batches: one batch per pipe read, so a burst of token deltas
/// costs the consumer a single wake-up.
public final class PiProcess: @unchecked Sendable {
    public struct Options: Sendable {
        public var agent = AgentConfig()
        public var workingDirectory = FileManager.default.homeDirectoryForCurrentUser
        /// Overrides the search for the executable when non-empty.
        public var executablePath = ""
        /// A saved session file to resume instead of starting a new chat.
        public var sessionFile: String?
        /// A saved session to copy into a new one, with its history.
        public var forkFile: String?
        public init() {}
    }

    public enum LaunchError: Error, LocalizedError {
        case executableNotFound
        public var errorDescription: String? {
            "Could not find the pi executable. Install Pi or set its path in Settings."
        }
    }

    public let events: AsyncStream<[PiEvent]>

    private let process = Process()
    private let stdin = Pipe()
    private let stdout = Pipe()
    private let writeQueue = DispatchQueue(label: "reins.pi.stdin")
    private let continuation: AsyncStream<[PiEvent]>.Continuation

    public init(options: Options = Options()) throws {
        guard let executable = Self.locate(override: options.executablePath) else {
            throw LaunchError.executableNotFound
        }

        (events, continuation) = AsyncStream.makeStream(of: [PiEvent].self, bufferingPolicy: .unbounded)

        process.executableURL = executable
        var arguments = ["--mode", "rpc"] + options.agent.arguments
        if let session = options.sessionFile { arguments += ["--session", session] }
        if let fork = options.forkFile { arguments += ["--fork", fork] }
        process.arguments = arguments
        process.currentDirectoryURL = options.workingDirectory
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = FileHandle.standardError

        let splitter = LineSplitter()
        let continuation = continuation
        stdout.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            let batch = splitter.feed(chunk).compactMap(PiEvent.parse(line:))
            if !batch.isEmpty { continuation.yield(batch) }
        }
        process.terminationHandler = { process in
            continuation.yield([.exited(code: process.terminationStatus)])
            continuation.finish()
        }

        try process.run()
    }

    /// Sends one RPC command. Safe to call from any thread.
    public func send(_ command: [String: Any]) {
        guard let json = try? JSONSerialization.data(withJSONObject: command) else { return }
        let line = json + [0x0A]
        let handle = stdin.fileHandleForWriting
        writeQueue.async { try? handle.write(contentsOf: line) }
    }

    /// Asks Pi to exit in an orderly way by closing its stdin.
    public func shutdown() {
        let handle = stdin.fileHandleForWriting
        writeQueue.async { try? handle.close() }
    }

    /// Apps launched from Finder do not get the shell's PATH, so look in the
    /// usual install locations first.
    public static func locate(override: String = "") -> URL? {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser.path
        let environment = ProcessInfo.processInfo.environment
        var candidates = [
            override.isEmpty ? nil : (override as NSString).expandingTildeInPath,
            environment["PI_BIN"],
            "\(home)/.local/bin/pi",
            "\(home)/.pi/agent/bin/pi",
            "/opt/homebrew/bin/pi",
            "/usr/local/bin/pi",
        ].compactMap { $0 }
        candidates += (environment["PATH"] ?? "").split(separator: ":").map { "\($0)/pi" }
        return candidates.first(where: fileManager.isExecutableFile(atPath:)).map(URL.init(fileURLWithPath:))
    }
}

/// Splits a byte stream on LF only, as Pi's framing requires. Used from the
/// pipe's serial read callback, so it needs no locking.
private final class LineSplitter: @unchecked Sendable {
    private var buffer = Data()

    func feed(_ chunk: Data) -> [Data] {
        buffer.append(chunk)
        var lines: [Data] = []
        var start = buffer.startIndex
        while let newline = buffer[start...].firstIndex(of: 0x0A) {
            if newline > start { lines.append(buffer[start..<newline]) }
            start = buffer.index(after: newline)
        }
        buffer = Data(buffer[start...])
        return lines
    }
}
