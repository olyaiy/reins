import AppKit
import Foundation
import Security
import SwiftUI

/// A model provider Pi can talk to, with what the app needs to show it.
struct Provider: Identifiable, Hashable {
    let id: String
    let name: String
    let blurb: String

    /// Providers Pi supports with a single API key, in the order Settings offers them.
    static let known: [Provider] = [
        Provider(id: "anthropic", name: "Anthropic", blurb: "Claude models"),
        Provider(id: "openai", name: "OpenAI", blurb: "GPT models"),
        Provider(id: "google", name: "Google Gemini", blurb: "Gemini models"),
        Provider(id: "deepseek", name: "DeepSeek", blurb: "DeepSeek models"),
        Provider(id: "openrouter", name: "OpenRouter", blurb: "One key for models from many providers"),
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
