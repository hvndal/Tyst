// swift-tools-version: 6.0
import PackageDescription

// TystDSP (C) and TystCore are portable and are unit-tested on any host.
// The remaining targets need Apple frameworks and are only declared there.
var products: [Product] = [
    .library(name: "TystDSP", targets: ["TystDSP"]),
    .library(name: "TystCore", targets: ["TystCore"]),
]

var targets: [Target] = [
    .target(
        name: "TystDSP",
        path: "TystDSP",
        publicHeadersPath: "include",
        linkerSettings: [.linkedLibrary("m", .when(platforms: [.linux]))]
    ),
    .target(name: "TystCore", dependencies: ["TystDSP"], path: "TystCore"),
    .testTarget(name: "TystCoreTests", dependencies: ["TystCore"], path: "Tests/TystCoreTests"),
    .testTarget(name: "TystDSPTests", dependencies: ["TystDSP", "TystCore"], path: "Tests/TystDSPTests"),
]

#if canImport(Darwin)
products += [
    .library(name: "TystDesign", targets: ["TystDesign"]),
    .library(name: "TystAudio", targets: ["TystAudio"]),
    .library(name: "TystHealth", targets: ["TystHealth"]),
    .library(name: "TystStore", targets: ["TystStore"]),
]
targets += [
    .target(name: "TystDesign", path: "TystDesign"),
    .target(name: "TystAudio", dependencies: ["TystCore", "TystDSP"], path: "TystAudio"),
    .target(name: "TystHealth", dependencies: ["TystCore"], path: "TystHealth"),
    .target(name: "TystStore", path: "TystStore"),
]
#endif

let package = Package(
    name: "TystPackages",
    platforms: [.iOS("18.1"), .macOS(.v15)],
    products: products,
    targets: targets
)
