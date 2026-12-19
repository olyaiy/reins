import Foundation
import Observation

/// Every model a harness can run, shared by all its chats and kept on disk.
///
/// One copy serves every chat. It's shown the moment the app opens, from
/// the last list saved, read off the main thread. A chat asks its harness
/// for the list when it starts, if nothing has this launch; after that Pi's
/// list is followed as it changes.
///
/// Pi refreshes its catalog from the providers in the background whenever
/// it starts, after it has already answered with the old one, and writes
/// what it learned to `~/.pi/agent/models-store.json`. So that folder is
/// watched, at no cost while nothing happens. When the store is written,
/// the newest running Pi, the one that has just refreshed, is asked again.
/// An answer that matches the last one byte for byte isn't parsed
/// (`ModelListRecord`) and changes nothing on screen.
///
/// Sign-ins and custom models live in files beside it. A running Pi doesn't
/// reread those, so a change there only makes the next chat to start ask.
@MainActor
@Observable
public final class HarnessCatalog {
    public static let pi = HarnessCatalog(name: "pi", watching: PiFiles.folder)
    public static let claudeCode = HarnessCatalog(name: "claude-code")

    public private(set) var models: [PiModel] = [] {
        didSet { index() }
    }
    /// How many models each provider has, for counts shown beside providers.
    public private(set) var countsByProvider: [String: Int] = [:]
    private var byID: [String: PiModel] = [:]

    /// True once a running harness has reported its list this launch.
    @ObservationIgnored public private(set) var isFresh = false
    /// A chat has asked and the answer hasn't come yet.
    @ObservationIgnored private var requested = false
    @ObservationIgnored private let file: URL

    /// Running processes that can be asked again, oldest first.
    @ObservationIgnored private var askers: [(owner: ObjectIdentifier, ask: () -> Void)] = []
    @ObservationIgnored private var watcher: FolderWatcher?
    @ObservationIgnored private var pendingAsk: Task<Void, Never>?

    private init(name: String, watching folder: URL? = nil) {
        file = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Reins/catalog/\(name)-models.txt")
        let file = file
        let legacy = file.deletingPathExtension().appendingPathExtension("json")
        Task.detached(priority: .userInitiated) {
            guard let saved = ModelListFile.read(file) ?? ModelListFile.readLegacy(legacy) else { return }
            await MainActor.run { [weak self] in
                // A live answer may have come first; it wins.
                guard let self, self.models.isEmpty else { return }
                self.models = saved
            }
        }
        if let folder {
            watcher = FolderWatcher(folder: folder, files: [PiFiles.store] + PiFiles.settings) { [weak self] changed in
                self?.inputsChanged(changed)
            }
        }
    }

    public func model(id: String) -> PiModel? { byID[id] }

    private func index() {
        var counts: [String: Int] = [:]
        var ids: [String: PiModel] = [:]
        ids.reserveCapacity(models.count)
        for model in models {
            counts[model.provider, default: 0] += 1
            ids[model.id] = ids[model.id] ?? model
        }
        countsByProvider = counts
        byID = ids
    }

    /// Whether a starting chat should ask its harness for the list. Only
    /// the first one does; the rest share the answer.
    func claimRefresh() -> Bool {
        guard !isFresh, !requested else { return false }
        requested = true
        return true
    }

    /// A request went unanswered (the process died): let another chat ask.
    func releaseClaim() {
        requested = false
    }

    func update(_ list: [PiModel]) {
        requested = false
        isFresh = true
        // The same answer as last time comes back as the very same array.
        guard !Self.identical(list, models), list != models else { return }
        models = list
        let file = file
        Task.detached(priority: .utility) { ModelListFile.write(list, to: file) }
    }

    /// Sign-ins or providers changed: the next chat to start asks again.
    public func invalidate() {
        isFresh = false
        requested = false
    }

    // MARK: Following changes

    /// A running process this catalog can ask again. The newest one asked
    /// is the one most likely to have finished its own refresh.
    func register(_ owner: AnyObject, ask: @escaping () -> Void) {
        let id = ObjectIdentifier(owner)
        askers.removeAll { $0.owner == id }
        askers.append((id, ask))
    }

    func unregister(_ owner: AnyObject) {
        let id = ObjectIdentifier(owner)
        askers.removeAll { $0.owner == id }
    }

    /// Some of Pi's catalog files changed.
    private func inputsChanged(_ changed: Set<String>) {
        // A running Pi won't see these; one started from now on will.
        if !changed.isDisjoint(with: PiFiles.settings) { invalidate() }
        guard changed.contains(PiFiles.store) else { return }
        // Writes come in bursts, one per provider, and Pi takes in the
        // whole refresh only after the last, so wait for a quiet moment.
        pendingAsk?.cancel()
        pendingAsk = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            if let ask = self.askers.last?.ask {
                self.requested = true
                ask()
            } else {
                // Nothing running to ask: the next chat to start will.
                self.invalidate()
            }
        }
    }

    private static func identical(_ a: [PiModel], _ b: [PiModel]) -> Bool {
        a.count == b.count && a.withUnsafeBufferPointer { pa in
            b.withUnsafeBufferPointer { pb in pa.baseAddress == pb.baseAddress }
        }
    }
}

/// Where Pi keeps what decides its model list.
enum PiFiles {
    /// Pi's own folder, or the one `PI_CODING_AGENT_DIR` moves it to.
    static let folder: URL = {
        if let moved = ProcessInfo.processInfo.environment["PI_CODING_AGENT_DIR"], !moved.isEmpty {
            return URL(fileURLWithPath: (moved as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent")
    }()
    /// Catalogs Pi refreshed from the providers.
    static let store = "models-store.json"
    /// Custom models and sign-ins.
    static let settings = ["models.json", "auth.json"]
}

/// Watches one folder for changes to a few files in it, using one kernel
/// event source and no polling.
///
/// Pi writes its catalog files in place while holding a lock, which it
/// takes and drops by creating and removing a folder beside the file, and
/// other writers replace files whole. Both change the folder, so the
/// folder's own events cover every write. On each, the files are looked at
/// (a stat each, microseconds) and only a real change is reported.
@MainActor
final class FolderWatcher {
    private let folder: URL
    private let files: [String]
    private let onChange: @MainActor (Set<String>) -> Void
    private var source: DispatchSourceFileSystemObject?
    private var stamps: [String: Stamp] = [:]

    private struct Stamp: Equatable {
        var size: Int64
        var modified: timespec
        var inode: UInt64

        static func == (a: Stamp, b: Stamp) -> Bool {
            a.size == b.size && a.inode == b.inode
                && a.modified.tv_sec == b.modified.tv_sec && a.modified.tv_nsec == b.modified.tv_nsec
        }
    }

    init(folder: URL, files: [String], onChange: @escaping @MainActor (Set<String>) -> Void) {
        self.folder = folder
        self.files = files
        self.onChange = onChange
        stamps = currentStamps()
        start()
    }

    private func start() {
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .link, .rename, .delete], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.folderChanged() }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        self.source = source
    }

    private func folderChanged() {
        let now = currentStamps()
        guard now != stamps else { return }
        let changed = Set(files.filter { now[$0] != stamps[$0] })
        stamps = now
        onChange(changed)
    }

    private func currentStamps() -> [String: Stamp] {
        var result: [String: Stamp] = [:]
        for name in files {
            var info = stat()
            guard stat(folder.appending(path: name).path, &info) == 0 else { continue }
            result[name] = Stamp(size: info.st_size, modified: info.st_mtimespec, inode: info.st_ino)
        }
        return result
    }

    isolated deinit {
        source?.cancel()
    }
}

/// The saved model list: one line per model, fields split by the ASCII unit
/// separator. Read with a single pass over the bytes, about ten times
/// quicker than decoding the same list from JSON.
enum ModelListFile {
    private static let header = "reins-models 1"
    private static let field: UInt8 = 0x1F
    private static let line: UInt8 = 0x0A

    static func write(_ models: [PiModel], to file: URL) {
        var text = header + "\n"
        text.reserveCapacity(models.count * 96)
        func clean(_ value: String) -> String {
            value.contains(where: { $0 == "\u{1F}" || $0.isNewline })
                ? String(value.map { $0 == "\u{1F}" || $0.isNewline ? " " : $0 }) : value
        }
        for model in models {
            let fields = [
                clean(model.provider), clean(model.modelID), clean(model.name),
                model.reasoning ? "1" : "0",
                model.contextWindow.map(String.init) ?? "",
                model.input.map(clean).joined(separator: ","),
                model.costInput.map { "\($0)" } ?? "",
                model.costOutput.map { "\($0)" } ?? "",
            ]
            text += fields.joined(separator: "\u{1F}")
            text += "\n"
        }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: file, options: .atomic)
        // The JSON copy earlier versions kept is no longer read.
        try? FileManager.default.removeItem(at: file.deletingPathExtension().appendingPathExtension("json"))
    }

    static func read(_ file: URL) -> [PiModel]? {
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
        return parse(data)
    }

    static func parse(_ data: Data) -> [PiModel]? {
        data.withUnsafeBytes { raw -> [PiModel]? in
            let bytes = raw.bindMemory(to: UInt8.self)
            guard let first = bytes.firstIndex(of: line),
                  String(decoding: UnsafeBufferPointer(rebasing: bytes[..<first]), as: UTF8.self) == header
            else { return nil }
            var models: [PiModel] = []
            models.reserveCapacity(bytes.count / 96)
            var fields: [UnsafeBufferPointer<UInt8>] = []
            fields.reserveCapacity(8)
            var start = first + 1
            var position = start
            while position < bytes.count {
                let byte = bytes[position]
                if byte == field || byte == line {
                    fields.append(UnsafeBufferPointer(rebasing: bytes[start..<position]))
                    start = position + 1
                    if byte == line {
                        if fields.count == 8, let model = model(from: fields) { models.append(model) }
                        fields.removeAll(keepingCapacity: true)
                    }
                }
                position += 1
            }
            return models
        }
    }

    private static func model(from fields: [UnsafeBufferPointer<UInt8>]) -> PiModel? {
        func text(_ index: Int) -> String { String(decoding: fields[index], as: UTF8.self) }
        func number(_ index: Int) -> Double? { fields[index].isEmpty ? nil : Double(text(index)) }
        let provider = text(0), modelID = text(1)
        guard !provider.isEmpty, !modelID.isEmpty else { return nil }
        let inputs = text(5)
        return PiModel(
            provider: provider, modelID: modelID, name: text(2),
            reasoning: fields[3].first == UInt8(ascii: "1"),
            contextWindow: fields[4].isEmpty ? nil : Int(text(4)),
            input: inputs.isEmpty ? [] : inputs.split(separator: ",").map(String.init),
            costInput: number(6), costOutput: number(7)
        )
    }

    /// The JSON list versions before this one saved.
    static func readLegacy(_ file: URL) -> [PiModel]? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode([PiModel].self, from: data)
    }
}
