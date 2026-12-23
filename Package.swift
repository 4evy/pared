// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "pared",
  platforms: [.macOS("27.0")],
  products: [
    .executable(name: "pared", targets: ["ParedCLI"]),
    .library(name: "ParedKit", targets: ["Pared"]),
  ],
  dependencies: [
    .package(url: "https://github.com/tuist/Noora", exact: "0.57.9"),
    .package(url: "https://github.com/apple/swift-algorithms", exact: "1.2.1"),
    .package(url: "https://github.com/apple/swift-argument-parser", exact: "1.8.2"),
    .package(url: "https://github.com/swiftlang/swift-subprocess", exact: "1.0.3"),
    .package(url: "https://github.com/swhitty/swift-timeout", exact: "0.4.1"),
    .package(url: "https://github.com/juri/terminal-ansi", exact: "0.4.0"),
  ],
  targets: [
    .target(name: "AssetBridge"),
    // Group sources by subsystem; Swift requires unique basenames in a target
    .target(
      name: "Pared",
      dependencies: [
        "AssetBridge",
        .product(name: "Noora", package: "Noora"),
        .product(name: "Algorithms", package: "swift-algorithms"),
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Subprocess", package: "swift-subprocess"),
        .product(name: "Timeout", package: "swift-timeout"),
        .product(name: "TerminalANSI", package: "terminal-ansi"),
      ],
      resources: [.process("Resources"), .embedInCode("VERSION")]),
    .executableTarget(name: "ParedCLI", dependencies: ["Pared"]),
  ]
)
