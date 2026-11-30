import Foundation

/// Hermes models from Nous Research, which Pi doesn't list on its own.
///
/// Two routes, both through Pi's `~/.pi/agent/models.json`:
/// - With OpenRouter connected, the Hermes models OpenRouter serves are
///   added to the `openrouter` provider. The list comes from OpenRouter's
///   public catalog, so it stays current.
/// - With a Nous Portal key, a `nous` provider points at Nous's own
///   OpenAI-compatible API, with the Hermes models that key can use.
enum NousResearch {
    static let provider = "nous"
    static let baseURL = URL(string: "https://inference-api.nousresearch.com/v1")!

    private static var modelsFile: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent/models.json")
    }

    /// Adds OpenRouter's Hermes models. Checks at most once a day.
    /// Returns true when the list of models changed.
    @discardableResult
    static func addOpenRouterHermes(force: Bool = false) async -> Bool {
        let key = "hermesOnOpenRouterChecked"
        if !force, let last = UserDefaults.standard.object(forKey: key) as? Date, Date().timeIntervalSince(last) < 86_400 { return false }
        guard let models = await fetchModels(from: URL(string: "https://openrouter.ai/api/v1/models")!, apiKey: nil) else { return false }
        let hermes = models.filter(isHermes)
        guard !hermes.isEmpty else { return false }
        update { file in
            var providers = file["providers"] as? [String: Any] ?? [:]
            var openrouter = providers["openrouter"] as? [String: Any] ?? [:]
            var list = (openrouter["models"] as? [[String: Any]] ?? []).filter { !isHermes($0) }
            list += hermes.map(entry)
            openrouter["models"] = list
            providers["openrouter"] = openrouter
            file["providers"] = providers
        }
        UserDefaults.standard.set(Date(), forKey: key)
        return true
    }

    /// Registers Nous's own API with the Hermes models this key can use.
    /// The key itself stays in the keychain; Pi reads it with a command.
    static func connect(keychainCommand: String, apiKey: String) async throws {
        guard let chosen = await hermesModels(token: apiKey) else {
            throw NSError(domain: "Reins", code: 1, userInfo: [NSLocalizedDescriptionKey: "Nous didn't accept the key, or couldn't be reached."])
        }
        NousPortal.signOut()
        update { file in
            var providers = file["providers"] as? [String: Any] ?? [:]
            providers[provider] = [
                "name": "Nous Research",
                "baseUrl": baseURL.absoluteString,
                "api": "openai-completions",
                "apiKey": keychainCommand,
                "models": chosen,
            ]
            file["providers"] = providers
        }
    }

    static func disconnect() {
        update { file in
            var providers = file["providers"] as? [String: Any] ?? [:]
            providers.removeValue(forKey: provider)
            file["providers"] = providers
        }
    }

    /// The Hermes models a key or Portal token can use, as Pi model entries.
    /// Nous also serves other labs' models; this keeps its own Hermes family,
    /// and everything only if it lists no Hermes model by name.
    static func hermesModels(token: String) async -> [[String: Any]]? {
        guard let models = await fetchModels(from: baseURL.appending(path: "models"), apiKey: token) else { return nil }
        let hermes = models.filter(isHermes)
        return (hermes.isEmpty ? models : hermes).map(entry)
    }

    // MARK: Helpers

    private static func isHermes(_ model: [String: Any]) -> Bool {
        let id = (model["id"] as? String ?? "").lowercased()
        let name = (model["name"] as? String ?? "").lowercased()
        return id.hasPrefix("nousresearch/") || id.contains("hermes") || name.contains("hermes")
    }

    /// OpenRouter-style catalog entry → a Pi model entry.
    private static func entry(_ model: [String: Any]) -> [String: Any] {
        let pricing = model["pricing"] as? [String: Any] ?? [:]
        func perMillion(_ key: String) -> Double {
            let value = (pricing[key] as? String).flatMap(Double.init) ?? (pricing[key] as? Double) ?? 0
            return (value * 1_000_000 * 1000).rounded() / 1000
        }
        let inputs = (model["architecture"] as? [String: Any])?["input_modalities"] as? [String] ?? ["text"]
        let top = model["top_provider"] as? [String: Any] ?? [:]
        var entry: [String: Any] = [
            "id": model["id"] as? String ?? "",
            "name": (model["name"] as? String ?? "").replacingOccurrences(of: "Nous: ", with: ""),
            "input": inputs.contains("image") ? ["text", "image"] : ["text"],
            "reasoning": model["reasoning"] is [String: Any]
                || (model["supported_parameters"] as? [String])?.contains("reasoning") == true,
            "cost": ["input": perMillion("prompt"), "output": perMillion("completion"), "cacheRead": 0, "cacheWrite": 0],
        ]
        if let context = model["context_length"] as? Int { entry["contextWindow"] = context }
        if let output = top["max_completion_tokens"] as? Int { entry["maxTokens"] = output }
        return entry
    }

    private static func fetchModels(from url: URL, apiKey: String?) async -> [[String: Any]]? {
        var request = URLRequest(url: url, timeoutInterval: 20)
        if let apiKey { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return root["data"] as? [[String: Any]]
    }

    /// Reads, changes and writes models.json, keeping everything else in it.
    private static func update(_ change: (inout [String: Any]) -> Void) {
        var file = (try? Data(contentsOf: modelsFile))
            .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        change(&file)
        guard let data = try? JSONSerialization.data(withJSONObject: file, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? FileManager.default.createDirectory(at: modelsFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: modelsFile, options: .atomic)
    }
}
