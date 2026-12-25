// swift-tools-version: 6.2
import PackageDescription

// Names the pebble-swift version this app uses. Build with `pebble build`.
let package = Package(
  name: "my-pebble-app",
  dependencies: [
    .package(url: "https://github.com/sGerli/pebble-swift", from: "0.1.0")
  ],
  targets: [
    .executableTarget(
      name: "App",
      dependencies: [.product(name: "Pebble", package: "pebble-swift")],
      path: "src/swift")
  ]
)
