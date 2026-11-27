// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "AppFeature", targets: ["AppFeature"]),
    ],
    dependencies: [
        // Declare third-party packages HERE (not via Xcode's "Add Package" UI)
        // so Renovate can see and update them, e.g.:
        // .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.17.0"),
    ],
    targets: [
        .target(name: "AppFeature"),
        .testTarget(name: "AppFeatureTests", dependencies: ["AppFeature"]),
    ],
    // Swift 5 mode keeps strict-concurrency diagnostics as warnings.
    // Move to .v6 once those warnings are resolved.
    swiftLanguageModes: [.v5]
)
