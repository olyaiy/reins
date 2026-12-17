import Foundation

/// What kind of trouble stopped a reply, read from the provider's error
/// text, so the chat can say it in plain words and offer the way forward.
public enum RunFailure: Sendable, Equatable {
    /// The account has run out of credits or its spending limit.
    case credits
    /// The provider is overloaded or limiting how fast you can ask.
    case busy
    /// The key was refused, or there isn't one.
    case signIn
    /// The chat no longer fits in what the model can read at once.
    case tooLong
    /// The provider couldn't be reached at all.
    case offline
    /// The model was retired or renamed.
    case modelGone
    /// Anything else.
    case other

    public init(_ text: String) {
        let t = text.lowercased()
        func has(_ words: String...) -> Bool { words.contains { t.contains($0) } }
        if has("credit balance", "insufficient_quota", "insufficient balance", "exceeded your current quota", "billing",
               "payment required", "out of credits", "spending limit", "402 ") {
            self = .credits
        } else if has("api key", "api_key", "authentication", "unauthorized", "permission_error", "invalid x-api-key",
                      "401 ", "403 ", "no credentials", "not logged in", "oauth") {
            self = .signIn
        } else if has("context length", "context window", "context_length", "prompt is too long", "too many tokens",
                      "maximum context", "input is too long", "request too large", "413 ") {
            self = .tooLong
        } else if has("rate limit", "rate_limit", "overloaded", "too many requests", "429 ", "529 ", "503 ",
                      "capacity", "try again later", "server is busy") {
            self = .busy
        } else if has("fetch failed", "enotfound", "econnrefused", "econnreset", "etimedout", "getaddrinfo",
                      "network", "socket hang up", "could not connect", "timed out", "offline") {
            self = .offline
        } else if has("model_not_found", "model not found", "does not exist", "no such model", "deprecated",
                      "decommissioned", "not supported model", "unknown model") {
            self = .modelGone
        } else {
            self = .other
        }
    }

    /// Whether another model from the same provider would run into it too.
    public var sharedByProvider: Bool {
        switch self {
        case .credits, .signIn, .offline: true
        default: false
        }
    }
}
