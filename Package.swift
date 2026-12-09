// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SolarMon",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SolarMonCore",
            targets: ["SolarMonCore"]
        ),
        .executable(
            name: "SolarMon",
            targets: ["SolarMon"]
        )
    ],
    targets: [
        .target(
            name: "SolarMonCore",
            path: "Sources/SolarMonCore"
        ),
        .executableTarget(
            name: "SolarMon",
            dependencies: ["SolarMonCore"],
            path: "Sources/SolarMon"
        ),
        .executableTarget(
            name: "SolarMonSelfTest",
            dependencies: ["SolarMonCore"],
            path: "Sources/SolarMonSelfTest"
        )
    ]
)
