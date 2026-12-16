// swift-tools-version: 6.2
import PackageDescription

// Xcode includes these same source files in the app. Only the portable test
// suite needs Swift Crypto on hosts that don't ship Apple's CryptoKit.
#if os(Linux)
let packages: [Package.Dependency] = [
  .package(url: "https://github.com/apple/swift-crypto.git", exact: "4.5.2")
]
let crypto: [Target.Dependency] = [.product(name: "Crypto", package: "swift-crypto")]
#else
let packages: [Package.Dependency] = []
let crypto: [Target.Dependency] = []
#endif

let package = Package(
  name: "VelluneCore",
  platforms: [.macOS(.v26)],
  dependencies: packages,
  targets: [
    .target(name: "VelluneCore", dependencies: crypto, path: "Vellune/Core"),
    .testTarget(name: "VelluneCoreTests", dependencies: ["VelluneCore"], path: "Tests/Core")
  ]
)
