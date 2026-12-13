// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TVBoxServer",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "TVBoxServer", targets: ["TVBoxServer"])],
    targets: [
        .executableTarget(
            name: "TVBoxServer",
            resources: [.copy("Resources/DefaultServe")]
        )
    ]
)
