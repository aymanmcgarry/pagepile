// swift-tools-version: 6.0
import PackageDescription

// The app's own model, tested without a Mac. Its files are links to the real ones; StandIns.swift takes the place of what only an iPhone has.
let package = Package(
    name: "AppRules",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "../../Core")],
    targets: [
        .target(name: "AppRules", dependencies: [.product(name: "BookstrataCore", package: "Core")]),
        .testTarget(name: "AppRulesTests", dependencies: ["AppRules"]),
    ]
)
