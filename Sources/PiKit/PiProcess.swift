import Foundation

/// One long-lived `pi --mode rpc` child process.
///
/// Commands go in as JSON lines on stdin. Records come back on stdout, are
/// parsed on the reading thread, and wait in one pending batch. The consumer
/// is woken once and takes everything that has arrived by the time it runs,
/// so however fast Pi streams, a busy main thread sees one batch per turn of
/// its run loop instead of one per pipe read.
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
        /// Which agent program runs the chat.
        public var harness: Harness = .pi
        public init() {}
    }

    public enum LaunchError: Error, LocalizedError {
        case executableNotFound
        public var errorDescription: String? {
            "Could not find the pi executable. Install Pi or set its path in Settings."
        }
    }

    /// Fires when records are waiting; `drain()` takes them. Several
    /// arrivals before the consumer runs make a single signal.
    public let signals: AsyncStream<Void>
    private let inbox = Inbox()

    /// The records as batches, for a single consumer that doesn't need
    /// `drain()` itself.
    public var events: AsyncStream<[PiEvent]> {
        let signals = signals
        let inbox = inbox
        return AsyncStream { continuation in
            let task = Task {
                for await _ in signals {
                    let batch = inbox.drain()
                    if !batch.isEmpty { continuation.yield(batch) }
                }
                let rest = inbox.drain()
                if !rest.isEmpty { continuation.yield(rest) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Everything received since the last call, oldest first.
    public func drain() -> [PiEvent] { inbox.drain() }

    private let process = Process()
    private let stdin = Pipe()
    private let stdout = Pipe()
    private let writeQueue = DispatchQueue(label: "reins.pi.stdin")
    private let continuation: AsyncStream<Void>.Continuation

    public init(options: Options = Options()) throws {
        guard let executable = Self.locate(override: options.executablePath) else {
            throw LaunchError.executableNotFound
        }

        (signals, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))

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
        let inbox = inbox
        stdout.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            let batch = splitter.feed(chunk).compactMap(PiEvent.parse(line:))
            if !batch.isEmpty, inbox.add(batch) { continuation.yield() }
        }
        process.terminationHandler = { process in
            _ = inbox.add([.exited(code: process.terminationStatus)])
            continuation.yield()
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

/// Parsed records waiting for the consumer.
private final class Inbox: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [PiEvent] = []

    /// Adds records; true when the consumer needs waking (it had taken
    /// everything before these arrived).
    func add(_ events: [PiEvent]) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let wasEmpty = pending.isEmpty
        pending += events
        return wasEmpty
    }

    func drain() -> [PiEvent] {
        lock.lock()
        defer { lock.unlock() }
        let taken = pending
        pending = []
        return taken
    }
}

/// Splits a byte stream on LF only, as Pi's framing requires. Used from the
/// pipe's serial read callback, so it needs no locking.
///
/// Each byte is looked at once. A long record, such as the model list
/// (over half a megabyte, arriving in a dozen pieces), is collected by
/// appending and never searched or copied again as more of it arrives.
final class LineSplitter: @unchecked Sendable {
    /// The start of a record whose end hasn't arrived.
    private var partial = Data()

    func feed(_ chunk: Data) -> [Data] {
        let newlines = Self.newlines(in: chunk)
        guard let first = newlines.first else {
            partial.append(chunk)
            return []
        }
        var lines: [Data] = []
        lines.reserveCapacity(newlines.count)
        let base = chunk.startIndex
        var start = base
        if !partial.isEmpty {
            partial.append(chunk[base..<base + first])
            lines.append(partial)
            partial = Data()
            start = base + first + 1
        }
        for offset in newlines where base + offset >= start {
            let end = base + offset
            if end > start { lines.append(chunk[start..<end]) }
            start = end + 1
        }
        if start < chunk.endIndex { partial = Data(chunk[start...]) }
        return lines
    }

    /// Offsets of every LF in the chunk, found with memchr.
    private static func newlines(in chunk: Data) -> [Int] {
        chunk.withUnsafeBytes { raw -> [Int] in
            guard let base = raw.baseAddress else { return [] }
            var found: [Int] = []
            var from = 0
            while from < raw.count, let hit = memchr(base + from, 0x0A, raw.count - from) {
                let offset = base.distance(to: UnsafeRawPointer(hit))
                found.append(offset)
                from = offset + 1
            }
            return found
        }
    }
}
