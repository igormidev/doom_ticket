// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "RollingNumbers",
  platforms: [.iOS(.v18), .macOS(.v15)],
  products: [.library(name: "RollingNumbers", targets: ["RollingNumbers"])],
  targets: [
    .target(name: "RollingNumbers", path: "Shared/RollingNumbers"),
    .testTarget(name: "RollingNumbersTests", dependencies: ["RollingNumbers"],
                path: "Tests/RollingNumbers"),
  ]
)
