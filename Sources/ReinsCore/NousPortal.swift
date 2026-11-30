import Foundation

/// Signing in to Nous Research with a Nous Portal account, instead of a key.
///
/// The Portal uses a device-code sign-in, the same one Hermes Agent uses. Pi
/// can't run it itself (`pi auth login` only knows built-in providers), so
/// Reins runs it and saves the tokens in auth.json the way Pi stores OAuth
/// credentials. A small Pi extension, loaded into every chat, registers the
/// `nous` provider and refreshes the tokens as they expire. The Hermes models
/// the account can use are saved beside it at sign-in.
enum NousPortal {
    static let portal = URL(string: "https://portal.nousresearch.com")!
    static let clientID = "hermes-cli"
    static let scope = "inference:invoke"

    private static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".pi/agent/reins")
    }
    static var extensionFile: URL { folder.appending(path: "nous-portal.ts") }
    static var modelsFile: URL { folder.appending(path: "nous-models.json") }

    /// Signed in with the Portal, as opposed to a key or not at all.
    static var isSignedIn: Bool { FileManager.default.fileExists(atPath: modelsFile.path) }

    /// Keeps the installed extension the same as the one this build carries.
    static func installExtension() {
        let data = Data(extensionSource.utf8)
        guard (try? Data(contentsOf: extensionFile)) != data else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: extensionFile, options: .atomic)
    }

    // MARK: Device code

    struct DeviceCode: Sendable {
        let page: URL
        let code: String
        let deviceCode: String
        let interval: Int
        let expiresIn: Int
    }

    struct Tokens: Sendable {
        let access: String
        let refresh: String
        /// Milliseconds since 1970, two minutes early, as Pi stores it.
        let expires: Int
    }

    static func start() async throws -> DeviceCode {
        let json = try await post("api/oauth/device/code", ["client_id": clientID, "scope": scope]).json
        guard let code = json["user_code"] as? String, let device = json["device_code"] as? String,
              let page = URL(string: (json["verification_uri_complete"] as? String) ?? (json["verification_uri"] as? String) ?? "")
        else { throw failure("Nous Portal didn't start sign-in.") }
        return DeviceCode(page: page, code: code, deviceCode: device,
                          interval: max(1, min((json["interval"] as? Int) ?? 5, 10)),
                          expiresIn: (json["expires_in"] as? Int) ?? 900)
    }

    /// Waits for the person to approve the code in their browser.
    static func waitForApproval(_ device: DeviceCode) async throws -> Tokens {
        var interval = device.interval
        let deadline = Date().addingTimeInterval(TimeInterval(device.expiresIn))
        while Date() < deadline {
            try await Task.sleep(for: .seconds(interval))
            let (status, json) = try await post("api/oauth/token", [
                "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
                "client_id": clientID,
                "device_code": device.deviceCode,
            ])
            if status == 200, let access = json["access_token"] as? String {
                return Tokens(access: access, refresh: json["refresh_token"] as? String ?? "", expires: expiry(json, access: access))
            }
            switch json["error"] as? String {
            case "authorization_pending": continue
            case "slow_down": interval += 5
            case "access_denied": throw failure("Sign-in was declined.")
            case "expired_token": throw failure("The sign-in code expired. Try again.")
            default: throw failure(json["error_description"] as? String ?? "Sign-in failed (\(status)).")
            }
        }
        throw failure("The sign-in code expired. Try again.")
    }

    /// Saves the sign-in where Pi and the extension look for it.
    static func finish(_ tokens: Tokens) async throws {
        installExtension()
        let models = await NousResearch.hermesModels(token: tokens.access) ?? []
        let data = try JSONSerialization.data(withJSONObject: models, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: modelsFile, options: .atomic)
        try ProviderAccounts.saveOAuth(NousResearch.provider, access: tokens.access, refresh: tokens.refresh, expires: tokens.expires)
        // The key route's provider entry would sit on top of this one.
        NousResearch.disconnect()
    }

    static func signOut() {
        try? FileManager.default.removeItem(at: modelsFile)
    }

    // MARK: Helpers

    private static func expiry(_ json: [String: Any], access: String) -> Int {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        if let seconds = json["expires_in"] as? Int { return now + (seconds - 120) * 1000 }
        let parts = access.split(separator: ".")
        if parts.count > 1 {
            var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
            if let data = Data(base64Encoded: payload),
               let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let exp = claims["exp"] as? Int { return (exp - 120) * 1000 }
        }
        return now + 10 * 60 * 1000
    }

    private static func post(_ path: String, _ fields: [String: String]) async throws -> (status: Int, json: [String: Any]) {
        var request = URLRequest(url: portal.appending(path: path), timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        request.httpBody = Data((body.percentEncodedQuery ?? "").utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, json)
    }

    private static func failure(_ message: String) -> NSError {
        NSError(domain: "Reins", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    /// The Pi extension, kept here so every build installs its own copy.
    static let extensionSource = #"""
/**
 * Sign in to Nous Research with a Nous Portal account, instead of an API key.
 *
 * Installed by Reins. Registers a `nous` provider whose credential comes from
 * the Portal's device-code sign-in, the same flow Hermes Agent uses. Pi keeps
 * the tokens in auth.json and refreshes them as they expire. The models this
 * account can use are saved next to this file at sign-in, so they're known
 * at startup without a network call.
 */
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const PORTAL = "https://portal.nousresearch.com";
const INFERENCE = "https://inference-api.nousresearch.com/v1";
const CLIENT_ID = "hermes-cli";
const SCOPE = "inference:invoke";
const here = typeof __dirname === "string" ? __dirname : dirname(fileURLToPath(import.meta.url));
const MODELS_FILE = join(here, "nous-models.json");

type Credentials = { access: string; refresh: string; expires: number };

function form(fields: Record<string, string>) {
	return new URLSearchParams(fields).toString();
}

/** When the access token stops working, two minutes early. */
function expiry(data: any): number {
	if (typeof data.expires_in === "number") return Date.now() + (data.expires_in - 120) * 1000;
	try {
		const claims = JSON.parse(Buffer.from(String(data.access_token).split(".")[1], "base64url").toString());
		if (typeof claims.exp === "number") return (claims.exp - 120) * 1000;
	} catch {}
	return Date.now() + 10 * 60 * 1000;
}

function sleep(ms: number, signal?: AbortSignal) {
	return new Promise<void>((resolve, reject) => {
		const timer = setTimeout(resolve, ms);
		signal?.addEventListener("abort", () => { clearTimeout(timer); reject(new Error("Sign-in cancelled")); }, { once: true });
	});
}

async function login(callbacks: any): Promise<Credentials> {
	const start = await fetch(`${PORTAL}/api/oauth/device/code`, {
		method: "POST",
		headers: { "Content-Type": "application/x-www-form-urlencoded" },
		body: form({ client_id: CLIENT_ID, scope: SCOPE }),
		signal: callbacks.signal,
	});
	if (!start.ok) throw new Error(`Nous Portal didn't start sign-in (${start.status})`);
	const device = await start.json();
	callbacks.onDeviceCode({
		verificationUri: device.verification_uri_complete || device.verification_uri,
		userCode: device.user_code,
	});

	let interval = Math.max(1, Math.min(Number(device.interval) || 5, 10)) * 1000;
	const deadline = Date.now() + (Number(device.expires_in) || 900) * 1000;
	while (Date.now() < deadline) {
		await sleep(interval, callbacks.signal);
		const response = await fetch(`${PORTAL}/api/oauth/token`, {
			method: "POST",
			headers: { "Content-Type": "application/x-www-form-urlencoded" },
			body: form({
				grant_type: "urn:ietf:params:oauth:grant-type:device_code",
				client_id: CLIENT_ID,
				device_code: device.device_code,
			}),
			signal: callbacks.signal,
		});
		const data = await response.json().catch(() => ({}));
		if (response.ok && data.access_token) {
			const credentials = { access: data.access_token, refresh: data.refresh_token ?? "", expires: expiry(data) };
			await saveModels(credentials.access).catch(() => {});
			return credentials;
		}
		if (data.error === "authorization_pending") continue;
		if (data.error === "slow_down") { interval += 5000; continue; }
		if (data.error === "access_denied") throw new Error("Sign-in was declined.");
		if (data.error === "expired_token") break;
		throw new Error(data.error_description || data.error || `Sign-in failed (${response.status})`);
	}
	throw new Error("The sign-in code expired. Try again.");
}

/** Nous refresh tokens work once; the new one replaces it. */
async function refreshToken(credentials: Credentials, signal?: AbortSignal): Promise<Credentials> {
	const response = await fetch(`${PORTAL}/api/oauth/token`, {
		method: "POST",
		headers: { "Content-Type": "application/x-www-form-urlencoded", "x-nous-refresh-token": credentials.refresh },
		body: form({ grant_type: "refresh_token", client_id: CLIENT_ID }),
		signal,
	});
	const data = await response.json().catch(() => ({}));
	if (!response.ok || !data.access_token) {
		throw new Error(data.error_description || data.error || `Couldn't refresh the Nous sign-in (${response.status})`);
	}
	return { access: data.access_token, refresh: data.refresh_token || credentials.refresh, expires: expiry(data) };
}

/** Saves the Hermes models this account can use, for the next start. */
async function saveModels(token: string) {
	const response = await fetch(`${INFERENCE}/models`, { headers: { Authorization: `Bearer ${token}` } });
	if (!response.ok) return;
	const all: any[] = (await response.json()).data ?? [];
	const isHermes = (m: any) => /hermes/i.test(`${m.id} ${m.name ?? ""}`) || String(m.id).toLowerCase().startsWith("nousresearch/");
	const chosen = all.some(isHermes) ? all.filter(isHermes) : all;
	const models = chosen.map((m) => {
		const price = (key: string) => Math.round(Number(m.pricing?.[key] ?? 0) * 1_000_000 * 1000) / 1000;
		const inputs: string[] = m.architecture?.input_modalities ?? ["text"];
		return {
			id: m.id,
			name: String(m.name ?? m.id).replace(/^Nous: /, ""),
			reasoning: Array.isArray(m.supported_parameters) ? m.supported_parameters.includes("reasoning") : /hermes-4|thinking/i.test(m.id),
			input: inputs.includes("image") ? ["text", "image"] : ["text"],
			cost: { input: price("prompt"), output: price("completion"), cacheRead: 0, cacheWrite: 0 },
			contextWindow: m.context_length ?? 131072,
			maxTokens: m.top_provider?.max_completion_tokens ?? 8192,
		};
	});
	writeFileSync(MODELS_FILE, JSON.stringify(models, null, 2));
}

function savedModels() {
	try {
		return existsSync(MODELS_FILE) ? JSON.parse(readFileSync(MODELS_FILE, "utf8")) : [];
	} catch {
		return [];
	}
}

export default function (pi: any) {
	pi.registerProvider("nous", {
		name: "Nous Research",
		baseUrl: INFERENCE,
		api: "openai-completions",
		models: savedModels(),
		oauth: {
			name: "Nous Portal",
			isSubscription: true,
			login,
			refreshToken,
			getApiKey: (credentials: Credentials) => credentials.access,
		},
	});
}
"""#
}
