// swift-tools-version: 6.0
import PackageDescription

// The rules of the app, with no screens. It builds on Linux too, so it can be tested without a Mac.
let package = Package(
    name: "BookstrataCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "BookstrataCore", targets: ["BookstrataCore"])],
    targets: [
        .systemLibrary(name: "CSQLite"),
        .target(name: "BookstrataCore", dependencies: [.target(name: "CSQLite", condition: .when(platforms: [.linux]))]),
        .testTarget(name: "BookstrataCoreTests", dependencies: ["BookstrataCore"]),
    ]
)
