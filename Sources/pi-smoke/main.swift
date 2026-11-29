import Foundation
import PiKit

// Headless check of the Pi RPC client: sends one prompt, prints the stream
// and the timings. Usage: swift run pi-smoke [prompt]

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
