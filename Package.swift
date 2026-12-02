// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Reins",
    platforms: [.macOS("26.0")],
    targets: [
        // Everything that talks to Pi; no UI.
        .target(name: "PiKit"),
        // Live state and services: open chats, settings, appearance, the
        // browser. Stays loaded for the life of the app.
        // Built testable so the UI, including a hot-reloaded copy, can use
        // its internal types without making them all public.
        .target(
            name: "ReinsCore",
            dependencies: ["PiKit"],
            swiftSettings: [.unsafeFlags(["-enable-testing"])]
        ),
        // Every screen. Linked into the app, and in developer mode rebuilt
        // and swapped in while the app runs.
        .target(name: "ReinsUI", dependencies: ["ReinsCore", "PiKit"], exclude: ["design-values.json"]),
        // The app: window, menus, and the live reloader.
        .executableTarget(name: "Reins", dependencies: ["ReinsUI", "ReinsCore", "PiKit"]),
        // Headless check: sends one prompt and prints the stream with timings.
        .executableTarget(name: "pi-smoke", dependencies: ["PiKit"]),
        // Times what the transcript pays per redraw: swift run -c release reins-bench
        .executableTarget(name: "reins-bench", dependencies: ["ReinsCore", "PiKit"]),
    ]
)
