import Foundation
import PiKit

// Headless check of the Pi RPC client: sends one prompt, prints the stream
// and the timings. Usage: swift run pi-smoke [prompt]
// `swift run pi-smoke --sleep-wake` checks that a chat put to sleep (its
// process shut down) wakes and carries on with its history.

if CommandLine.arguments.contains("--sleep-wake") {
    // --harness claude-code runs the same check on Claude Code.
    let name = CommandLine.arguments.firstIndex(of: "--harness").map { CommandLine.arguments[$0 + 1] } ?? "pi"
    await sleepWakeCheck(harness: Harness(rawValue: name) ?? .pi)
    exit(0)
}

let arguments = CommandLine.arguments.dropFirst().joined(separator: " ")
let prompt = arguments.isEmpty ? "Say hello in five words." : arguments

let clock = ContinuousClock()
let launched = clock.now
let pi = try PiProcess()
pi.send(["type": "get_state"])

var promptSent = launched
var sawFirstToken = false

func milliseconds(_ duration: Duration) -> Int {
    Int(duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000)
}

stream: for await batch in pi.events {
    for event in batch {
        switch event {
        case .response("get_state", _, _, .state(let state)):
            print("[ready in \(milliseconds(clock.now - launched)) ms, model: \(state.model?.name ?? "none")]")
            promptSent = clock.now
            pi.send(["type": "prompt", "message": prompt])
        case .response(let command, false, let error, _):
            print("[\(command) failed: \(error ?? "unknown")]")
            break stream
        case .textDelta(let delta):
            if !sawFirstToken {
                sawFirstToken = true
                print("[first token after \(milliseconds(clock.now - promptSent)) ms]")
            }
            print(delta, terminator: "")
            fflush(stdout)
        case .assistantMessage(_, let stopReason, let error):
            print("\n[message end: \(stopReason)\(error.map { ", error: \($0)" } ?? "")]")
        case .agentSettled:
            print("[settled after \(milliseconds(clock.now - promptSent)) ms]")
            break stream
        case .exited(let code):
            print("[pi exited: \(code)]")
            break stream
        default:
            break
        }
    }
}
pi.shutdown()

@MainActor
func sleepWakeCheck(harness: Harness) async {
    func wait(_ what: String, _ done: () -> Bool) async {
        for _ in 0..<1200 where !done() { try? await Task.sleep(for: .milliseconds(50)) }
        if !done() { print("FAIL: timed out waiting for \(what)"); exit(1) }
    }
    func piCount() -> Int {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-P", String(getpid())]
        let out = Pipe()
        task.standardOutput = out
        try? task.run()
        task.waitUntilExit()
        return String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .split(separator: "\n").count
    }
    var options = PiProcess.Options()
    options.harness = harness
    // The cheapest model, where the harness has a choice.
    if harness == .claudeCode { options.agent.defaultModel = "haiku" }
    let chat = ChatSession(options: options, title: "Reins sleep check")
    chat.send("Reply with just the word: apple")
    await wait("first reply") { !chat.isRunning && chat.sessionFile != nil }
    let model = chat.model
    print("first reply: \(chat.messages.last?.text ?? "-"), model \(model?.id ?? "-"), \(chat.availableModels.count) models, \(chat.commands.count) commands, levels \(chat.thinkingLevels), processes \(piCount())")
    print("session file: \(chat.sessionFile ?? "-")")
    chat.sleep()
    await wait("process to exit") { piCount() == 0 }
    print("asleep: \(chat.isAsleep), processes \(piCount())")
    let clock = ContinuousClock()
    let woke = clock.now
    chat.send("What word did you just reply with? Reply with just that word.")
    await wait("second reply") { !chat.isRunning }
    try? await Task.sleep(for: .milliseconds(300))
    let answer = chat.messages.last?.text ?? ""
    print("second reply: \(answer) in \(clock.now - woke), model \(chat.model?.id ?? "-"), processes \(piCount())")
    let ok = !chat.isAsleep && answer.lowercased().contains("apple") && chat.model == model && chat.status == .ready
    if let file = chat.sessionFile { try? FileManager.default.trashItem(at: URL(fileURLWithPath: file), resultingItemURL: nil) }
    chat.close()
    print(ok ? "PASS" : "FAIL")
    if !ok { exit(1) }
}
