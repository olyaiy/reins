// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Reins",
    platforms: [.macOS("26.0")],
    targets: [
        // Everything that talks to Pi; no UI.
        .target(name: "PiKit"),
        // The macOS app.
        .executableTarget(name: "Reins", dependencies: ["PiKit"]),
        // Headless check: sends one prompt and prints the stream with timings.
        .executableTarget(name: "pi-smoke", dependencies: ["PiKit"]),
    ]
)
