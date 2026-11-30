import AppKit
import Foundation
import PiKit
import Security
import SwiftUI

/// A model provider Pi can talk to, with what the app needs to show it.
struct Provider: Identifiable, Hashable {
    let id: String
    let name: String
    let blurb: String
    /// Set when Pi can sign in with an account instead of an API key:
    /// the account's name, as in "Sign in with ChatGPT".
    var account: String? = nil
    /// False for providers that only work by signing in.
    var takesAPIKey = true
    /// The Pi provider an account sign-in connects, when it differs: signing
    /// in to OpenAI with ChatGPT connects `openai-codex`.
    var accountProvider: String? = nil

    /// Every Pi provider id this row stands for.
    var ids: [String] { [id] + (accountProvider.map { [$0] } ?? []) }

    /// Providers Pi supports, in the order Settings offers them.
    static let known: [Provider] = [
        Provider(id: "anthropic", name: "Anthropic", blurb: "Claude models"),
        Provider(id: "openai", name: "OpenAI", blurb: "GPT models, on your ChatGPT plan or an API key", account: "ChatGPT", accountProvider: "openai-codex"),
        Provider(id: "github-copilot", name: "GitHub Copilot", blurb: "Models on your Copilot plan", account: "GitHub", takesAPIKey: false),
        Provider(id: "google", name: "Google Gemini", blurb: "Gemini models"),
        Provider(id: "deepseek", name: "DeepSeek", blurb: "DeepSeek models"),
        Provider(id: "openrouter", name: "OpenRouter", blurb: "One key for models from many providers", account: "OpenRouter"),
        Provider(id: "nous", name: "Nous Research", blurb: "Hermes models, on your Nous Portal account or an API key", account: "Nous Portal"),
        Provider(id: "vercel-ai-gateway", name: "Vercel AI Gateway", blurb: "Route requests through your gateway"),
        Provider(id: "mistral", name: "Mistral", blurb: "Mistral models"),
        Provider(id: "groq", name: "Groq", blurb: "Fast open models"),
        Provider(id: "xai", name: "xAI", blurb: "Grok models"),
        Provider(id: "moonshotai", name: "Moonshot", blurb: "Kimi models"),
        Provider(id: "zai", name: "Z.ai", blurb: "GLM models"),
        Provider(id: "fireworks", name: "Fireworks", blurb: "Fast open models"),
        Provider(id: "together", name: "Together AI", blurb: "Open models"),
        Provider(id: "huggingface", name: "Hugging Face", blurb: "Open models"),
        Provider(id: "cerebras", name: "Cerebras", blurb: "Very fast open models"),
    ]

    static func named(_ id: String) -> Provider {
        known.first { $0.id == id } ?? Provider(id: id, name: displayName(id), blurb: "")
    }

    nonisolated static func displayName(_ provider: String) -> String {
        switch provider {
        case "anthropic": "Anthropic"
        case "deepseek": "DeepSeek"
        case "openai": "OpenAI"
        case "openai-codex": "OpenAI Codex"
        case "openrouter": "OpenRouter"
        case "google", "gemini": "Google"
        case let p where p.hasPrefix("vercel"): "Vercel AI Gateway"
        default: provider.prefix(1).uppercased() + provider.dropFirst()
        }
    }
}

/// Reads and writes Pi's credential file. Keys entered in the app are kept
/// in the login keychain; auth.json only holds the command Pi runs to read
/// them back, which is a format Pi documents.
enum ProviderAccounts {
    private static var authFile: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent/auth.json")
    }

    private static func keychainService(_ provider: String) -> String { "harness.\(provider)" }

    /// The command Pi runs to read a stored key from the keychain.
    static func keychainCommand(_ provider: String) -> String {
        "!security find-generic-password -s '\(keychainService(provider))' -w"
    }

    /// Provider ids that have a stored credential.
    static func connected() -> Set<String> {
        Set(readAuth().keys)
    }

    static func connect(_ provider: String, apiKey: String) throws {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        try saveToKeychain(service: keychainService(provider), secret: key)
        var auth = readAuth()
        auth[provider] = [
            "type": "api_key",
            "key": "!security find-generic-password -s '\(keychainService(provider))' -w",
        ]
        try writeAuth(auth)
    }

    /// Saves an account sign-in the way Pi stores its own OAuth credentials.
    static func saveOAuth(_ provider: String, access: String, refresh: String, expires: Int) throws {
        var auth = readAuth()
        auth[provider] = ["type": "oauth", "access": access, "refresh": refresh, "expires": expires]
        try writeAuth(auth)
    }

    static func disconnect(_ provider: String) throws {
        var auth = readAuth()
        auth.removeValue(forKey: provider)
        try writeAuth(auth)
        // Only remove keychain items this app created.
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService(provider),
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func readAuth() -> [String: Any] {
        guard let data = try? Data(contentsOf: authFile),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [:] }
        return object
    }

    private static func writeAuth(_ auth: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: auth, options: [.prettyPrinted, .sortedKeys])
        try FileManager.default.createDirectory(at: authFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: authFile, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: authFile.path)
    }

    private static func saveToKeychain(service: String, secret: String) throws {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        SecItemDelete(base as CFDictionary)
        var item = base
        item[kSecAttrAccount as String] = NSUserName()
        item[kSecValueData as String] = Data(secret.utf8)
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [
                NSLocalizedDescriptionKey: "Couldn't save the key to your keychain (\(status)).",
            ])
        }
    }
}


/// Signing in to a provider with an account, through Pi's device-code flow:
/// Pi prints a page and a short code, the person enters the code there, and
/// Pi saves the credential when they're done. Shown inline, no dialogs.
@MainActor
@Observable
final class AccountSignIn {
    enum State: Equatable {
        case starting
        case waiting(page: URL, code: String)
        case finished
        case failed(String)
    }

    let provider: String
    private(set) var state: State = .starting
    /// Sign-ins in progress; a rebuilt app waits for them before taking over.
    private(set) static var active = 0
    @ObservationIgnored private var process: Process? {
        didSet {
            if oldValue == nil, process != nil { Self.active += 1 }
            if oldValue != nil, process == nil { Self.active -= 1 }
        }
    }
    @ObservationIgnored private var output = ""
    /// Nous Portal sign-in, which Reins runs itself.
    @ObservationIgnored private var nativeTask: Task<Void, Never>? {
        didSet {
            if oldValue == nil, nativeTask != nil { Self.active += 1 }
            if oldValue != nil, nativeTask == nil { Self.active -= 1 }
        }
    }

    init(provider: String) { self.provider = provider }

    /// `pi auth login` insists on a terminal, so it runs under `script`,
    /// which gives it one.
    func start(executablePath: String) {
        if provider == NousResearch.provider { return startNousPortal() }
        guard let pi = PiProcess.locate(override: executablePath) else {
            state = .failed("Couldn't find Pi.")
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/script")
        process.arguments = ["-q", "/dev/null", pi.path, "auth", "login", provider, "--no-browser"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        process.standardInput = Pipe()
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = String(decoding: handle.availableData, as: UTF8.self)
            guard !chunk.isEmpty else { handle.readabilityHandler = nil; return }
            Task { @MainActor in
                guard let self else { return }
                self.output += chunk
                self.read(self.output)
            }
        }
        process.terminationHandler = { [weak self] process in
            let ok = process.terminationStatus == 0
            Task { @MainActor in
                guard let self, self.process != nil else { return }
                self.process = nil
                if ok { self.state = .finished } else if case .waiting = self.state {
                    self.state = .failed("Sign-in didn't finish. Try again.")
                } else if self.state != .finished {
                    self.state = .failed(Self.lastLine(self.output) ?? "Sign-in failed.")
                }
            }
        }
        do {
            try process.run()
            self.process = process
        } catch {
            state = .failed("Couldn't start Pi.")
        }
    }

    func cancel() {
        let running = process
        process = nil
        running?.terminate()
        nativeTask?.cancel()
        nativeTask = nil
    }

    private func startNousPortal() {
        nativeTask = Task { @MainActor [weak self] in
            do {
                let device = try await NousPortal.start()
                guard let self, !Task.isCancelled else { return }
                self.state = .waiting(page: device.page, code: device.code)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(device.code, forType: .string)
                NSWorkspace.shared.open(device.page)
                let tokens = try await NousPortal.waitForApproval(device)
                try await NousPortal.finish(tokens)
                guard !Task.isCancelled else { return }
                self.nativeTask = nil
                self.state = .finished
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.nativeTask = nil
                self.state = .failed(error.localizedDescription)
            }
        }
    }

    /// Picks out the sign-in page, and the short code when the provider uses
    /// one ("Open <page> and enter code: ABCD-12345"). Providers that sign in
    /// through the browser only give a page.
    private func read(_ output: String) {
        let clean = output.replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression)
        guard case .starting = state,
              let line = clean.components(separatedBy: .newlines).first(where: { $0.contains("https://") }),
              let urlText = line.split(separator: " ").first(where: { $0.hasPrefix("https://") }),
              let url = URL(string: String(urlText))
        else { return }
        let code = line.range(of: "code:").map { line[$0.upperBound...].trimmingCharacters(in: .whitespaces) } ?? ""
        let looksLikeCode = code.range(of: "^[A-Za-z0-9]{3,10}(-[A-Za-z0-9]{3,10})?$", options: .regularExpression) != nil
        state = .waiting(page: url, code: looksLikeCode ? code : "")
        // Copy the code so it's ready to paste, and open the page in the
        // default browser right away.
        if looksLikeCode {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code, forType: .string)
        }
        NSWorkspace.shared.open(url)
    }

    private static func lastLine(_ output: String) -> String? {
        output.replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression)
            .components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.last { !$0.isEmpty }
    }
}
