import AppKit
import CoreServices
import Foundation
import Observation
import SwiftUI

/// Rebuilds the UI while the app runs and swaps it in.
///
/// Developer mode only. A file-system watch (no polling) notices saved Swift
/// files under `Sources/ReinsUI`. Swift's own incremental compiler rebuilds
/// just what changed, in parallel, into a fresh library that borrows
/// everything else from the running app. The window's content is then
/// rebuilt from it in one frame. Chats, Pi processes and settings live in
/// ReinsCore, which never reloads, so nothing is lost. A failed build changes
/// nothing: the old UI keeps running and the error shows in a small pill.
///
/// Edits outside the UI (ReinsCore, PiKit, the app target) can't be swapped
/// live; the pill offers a quick restart that brings the window back as it was.
@MainActor
@Observable
final class LiveReload {
    static let shared = LiveReload()

    enum Status: Equatable {
        case idle
        case building
        case reloaded(seconds: Double)
        case failed(message: String, file: String?)
        /// Files outside the UI changed; they need the app rebuilt.
        case needsRestart
        /// Building the new app in the background; this one keeps working.
        case restarting
        /// Built; waiting for a reply to finish before swapping.
        case waitingForReply
    }

    private(set) var status: Status = .idle
    /// The current way to build the window's content.
    private(set) var root: UIRoot?
    /// Bumped on every swap, so SwiftUI rebuilds the window from the new code.
    private(set) var generation = 0
    /// Whether the watcher is running.
    private(set) var isActive = false
    /// The last compiler output, for the developer settings.
    private(set) var lastLog = ""

    @ObservationIgnored private var stream: FSEventStreamRef?
    @ObservationIgnored private var pending = false
    @ObservationIgnored private var building = false
    @ObservationIgnored private var debounce: Task<Void, Never>?
    @ObservationIgnored private var loadedHandles: [UnsafeMutableRawPointer] = []
    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var restartDebounce: Task<Void, Never>?

    /// The model to save and wait on when swapping in a rebuilt app.
    func attach(_ model: AppModel) { self.model = model }

    private init() {}

    // MARK: Paths

    /// The repository Reins was built from, written into Info.plist by the
    /// bundle script; when run from SwiftPM directly, worked out from this file.
    nonisolated static var sourceRoot: URL? {
        if let path = Bundle.main.object(forInfoDictionaryKey: "ReinsSourceRoot") as? String {
            return URL(fileURLWithPath: path)
        }
        // .../Sources/ReinsCore/LiveReload.swift → the repository root.
        let here = URL(fileURLWithPath: #filePath)
        let root = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return FileManager.default.fileExists(atPath: root.appending(path: "Package.swift").path) ? root : nil
    }

    /// Where SwiftPM put the compiled modules this binary was linked from.
    nonisolated static var buildProducts: URL? {
        if let path = Bundle.main.object(forInfoDictionaryKey: "ReinsBuildProducts") as? String {
            return URL(fileURLWithPath: path)
        }
        // Running straight out of .build: the binary sits next to the modules.
        let dir = Bundle.main.executableURL?.deletingLastPathComponent()
        return dir.flatMap { FileManager.default.fileExists(atPath: $0.appending(path: "ReinsCore.swiftmodule").path) ? $0 : nil }
    }

    /// True when this copy of Reins can rebuild itself.
    nonisolated static var isAvailable: Bool { sourceRoot != nil && buildProducts != nil }

    private var uiSources: URL? { Self.sourceRoot?.appending(path: "Sources/ReinsUI") }

    private var workDirectory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appending(path: "Reins/live")
    }

    // MARK: Lifecycle

    /// The UI the app was built with, used until the first reload.
    func start(with initial: UIRoot, watch: Bool) {
        if root == nil { root = initial }
        if watch { startWatching() } else { stopWatching() }
    }

    func startWatching() {
        guard !isActive, Self.isAvailable, let root = Self.sourceRoot else { return }
        DesignValues.shared.reload()
        clearOldCopies()
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )
        let callback: FSEventStreamCallback = { _, info, count, paths, _, _ in
            guard let info else { return }
            let reload = Unmanaged<LiveReload>.fromOpaque(info).takeUnretainedValue()
            let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
            MainActor.assumeIsolated { reload.changed(Array(list.prefix(count))) }
        }
        guard let stream = FSEventStreamCreate(
            nil, callback, &context, [root.appending(path: "Sources").path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.05,
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer)
        ) else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        self.stream = stream
        isActive = true
        // Warm the incremental build so the first real edit is quick.
        Task { await build(swap: false) }
    }

    func stopWatching() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
        isActive = false
        status = .idle
    }

    /// Rebuilds and swaps now, without waiting for a file change.
    func reloadNow() {
        guard Self.isAvailable else { return }
        Task { await build(swap: true) }
    }

    private func changed(_ paths: [String]) {
        // Design values apply instantly: no compile, no swap.
        // File events can report a path in different case; macOS folders ignore it.
        if paths.contains(where: { $0.lowercased().hasSuffix("/reinsui/design-values.json") }) {
            DesignValues.shared.reload()
        }
        let swift = paths.filter { $0.hasSuffix(".swift") }
        guard !swift.isEmpty, let ui = uiSources?.path.lowercased() else { return }
        // After a failed app build the running app is behind its sources, so
        // any edit, even to a screen, retries the whole build.
        if appBehind || swift.contains(where: { !$0.lowercased().hasPrefix(ui + "/") }) {
            // App code changed: build the new app in the background, then
            // swap it in seamlessly. Edits often come in bursts; wait for a pause.
            guard status != .restarting, status != .waitingForReply else { return }
            status = .needsRestart
            restartDebounce?.cancel()
            restartDebounce = Task {
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled, let model = self.model else { return }
                self.restart(saving: model)
            }
            return
        }
        // Editors often write a file in several steps; wait for them to settle.
        debounce?.cancel()
        debounce = Task {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            await build(swap: true)
        }
    }

    // MARK: Building

    private func build(swap: Bool) async {
        if building { pending = pending || swap; return }
        guard let sources = uiSources, let products = Self.buildProducts else { return }
        building = true
        if swap { status = .building }
        generationCounter += 1
        let output = workDirectory.appending(path: "ReinsUI-\(ProcessInfo.processInfo.processIdentifier)-\(generationCounter).dylib")
        let started = Date()
        // Always build to one path: Swift turns incremental builds off when the
        // arguments change. Each version is then copied to its own name,
        // because the system won't load a second library from the same path.
        let built = workDirectory.appending(path: "ReinsUI.dylib")
        let result = await Self.compile(sources: sources, products: products, work: workDirectory, output: built)
        if result.ok {
            try? FileManager.default.removeItem(at: output)
            try? FileManager.default.copyItem(at: built, to: output)
        }
        lastLog = result.log
        building = false

        if !result.ok {
            status = .failed(message: result.firstError ?? "The UI didn't build.", file: result.errorFile)
        } else if swap {
            if let next = load(output) {
                root = next
                generation += 1
                status = .reloaded(seconds: Date().timeIntervalSince(started))
            } else {
                status = .failed(message: String(cString: dlerror()), file: nil)
            }
        } else {
            try? FileManager.default.removeItem(at: output)
        }

        if pending {
            pending = false
            await build(swap: true)
        }
    }
    @ObservationIgnored private var generationCounter = 0

    private func load(_ url: URL) -> UIRoot? {
        guard let handle = dlopen(url.path, RTLD_NOW | RTLD_LOCAL),
              let symbol = dlsym(handle, "reins_ui_root")
        else { return nil }
        loadedHandles.append(handle)
        typealias Entry = @convention(c) () -> UnsafeMutableRawPointer
        let entry = unsafeBitCast(symbol, to: Entry.self)
        return Unmanaged<UIRoot>.fromOpaque(entry()).takeRetainedValue()
    }

    /// Old copies can't be unloaded while they run, but their files can go
    /// once a new session starts.
    private func clearOldCopies() {
        let files = (try? FileManager.default.contentsOfDirectory(at: workDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "dylib" && file.lastPathComponent != "ReinsUI.dylib" {
            try? FileManager.default.removeItem(at: file)
        }
    }

    struct CompileResult: Sendable {
        var ok: Bool
        var log: String
        var firstError: String?
        var errorFile: String?
    }

    /// Swift's incremental driver: recompiles only the files an edit affects,
    /// in parallel, and links a library that leaves everything from ReinsCore
    /// and PiKit to be found in the running app.
    nonisolated static func compile(sources: URL, products: URL, work: URL, output: URL) async -> CompileResult {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: work.appending(path: "objects"), withIntermediateDirectories: true)
        let files = ((try? fileManager.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "swift" }
            .sorted { $0.path < $1.path }

        var map: [String: [String: String]] = ["": ["swift-dependencies": work.appending(path: "objects/module.swiftdeps").path]]
        for file in files {
            let name = file.deletingPathExtension().lastPathComponent
            map[file.path] = [
                "object": work.appending(path: "objects/\(name).o").path,
                "swift-dependencies": work.appending(path: "objects/\(name).swiftdeps").path,
            ]
        }
        let mapURL = work.appending(path: "output-file-map.json")
        if let data = try? JSONSerialization.data(withJSONObject: map) { try? data.write(to: mapURL) }

        let cores = ProcessInfo.processInfo.activeProcessorCount
        var arguments = [
            "-incremental", "-enable-batch-mode", "-j", String(cores),
            "-Onone", "-swift-version", "6", "-parse-as-library",
            "-target", "arm64-apple-macos26.0",
            "-module-name", "ReinsUI",
            "-I", products.path, "-I", products.appending(path: "Modules").path,
            "-output-file-map", mapURL.path,
            "-emit-library", "-o", output.path,
            "-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup",
        ]
        arguments += files.map(\.path)

        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
            process.arguments = ["swiftc"] + arguments
            process.currentDirectoryURL = sources
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            process.terminationHandler = { process in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let log = String(decoding: data, as: UTF8.self)
                let errorLine = log.split(separator: "\n").first { $0.contains("error:") }.map(String.init)
                var message: String?
                var file: String?
                if let errorLine {
                    // "/path/File.swift:12:5: error: message"
                    let parts = errorLine.components(separatedBy: ": error: ")
                    message = parts.last?.trimmingCharacters(in: .whitespaces)
                    if parts.count > 1, let location = parts.first {
                        file = (location as NSString).lastPathComponent
                    }
                }
                continuation.resume(returning: CompileResult(
                    ok: process.terminationStatus == 0, log: log, firstError: message, errorFile: file
                ))
            }
            do { try process.run() } catch {
                continuation.resume(returning: CompileResult(ok: false, log: "\(error)", firstError: "Couldn't start the Swift compiler.", errorFile: nil))
            }
        }
    }

    // MARK: Restart

    /// Builds the new app (incrementally) while this one keeps working,
    /// waits until no reply is streaming, then hands over to it: it opens
    /// hidden in this window's place with the same chats and page, and this
    /// copy quits the moment it's ready. No visible quit and relaunch.
    /// Set when an app build failed: the next edit rebuilds the whole app.
    private var appBehind = false

    func restart(saving model: AppModel) {
        guard let root = Self.sourceRoot, status != .restarting, status != .waitingForReply else { return }
        self.model = model
        status = .restarting
        // This copy's modules are about to be replaced; don't reload against them.
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            self.stream = nil
            isActive = false
        }
        Task {
            let result = await Self.buildApp(root: root)
            guard result.ok else {
                appBehind = true
                status = .failed(message: result.message, file: nil)
                startWatching()
                return
            }
            let idle: @MainActor () -> Bool = { !model.chats.contains(where: \.isRunning) && AccountSignIn.active == 0 }
            while true {
                while !idle() {
                    status = .waitingForReply
                    try? await Task.sleep(for: .milliseconds(300))
                }
                status = .restarting
                model.saveForRestart()
                switch await Handoff.launch(root.appending(path: "build/Reins.app"), stillIdle: idle) {
                case .tookOver:
                    return
                case .busy:
                    // Something started during the swap; wait for it to finish.
                    continue
                case .failed:
                    status = .failed(message: "The rebuilt app didn't start.", file: nil)
                    startWatching()
                    return
                }
            }
        }
    }

    nonisolated private static func buildApp(root: URL) async -> (ok: Bool, message: String) {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            // The incremental debug build: a few seconds for a one-file change.
            process.arguments = [root.appending(path: "scripts/bundle.sh").path, "--dev"]
            process.currentDirectoryURL = root
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            process.terminationHandler = { process in
                let log = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                let line = log.split(separator: "\n").first { $0.contains("error:") }.map(String.init) ?? "The app didn't build."
                continuation.resume(returning: (process.terminationStatus == 0, line))
            }
            do { try process.run() } catch { continuation.resume(returning: (false, "Couldn't start the build.")) }
        }
    }
}
