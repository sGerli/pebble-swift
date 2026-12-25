// swift-tools-version: 6.2
import PackageDescription

// SwiftPM only distributes this package. Apps are compiled by the Pebble SDK's
// build, through Tools/pebble_swift.py.
let package = Package(
  name: "pebble-swift",
  products: [.library(name: "Pebble", targets: ["Pebble"])],
  targets: [
    .systemLibrary(name: "CPebble"),
    .target(
      name: "Pebble", dependencies: ["CPebble"],
      swiftSettings: [.enableExperimentalFeature("Embedded")]),
  ]
)
