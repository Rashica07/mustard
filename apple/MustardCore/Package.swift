// swift-tools-version: 6.2
import PackageDescription

// GRDB is fetched and patched for SQLCipher by tools/get_grdb.sh; run that once first.
let package = Package(
  name: "MustardCore",
  platforms: [.macOS("27.0")],
  products: [.library(name: "MustardCore", targets: ["MustardCore"]), .library(name: "MustardData", targets: ["MustardData"])],
  dependencies: [.package(path: "../vendor/GRDB")],
  targets: [
    .target(name: "MustardCore"),
    .target(name: "MustardData", dependencies: ["MustardCore", .product(name: "GRDB", package: "GRDB")], resources: [.copy("SQL")]),
    .testTarget(name: "MustardCoreTests", dependencies: ["MustardCore"]),
    .testTarget(name: "MustardDataTests", dependencies: ["MustardData", .product(name: "GRDB", package: "GRDB")]),
  ],
  swiftLanguageModes: [.v6]
)
