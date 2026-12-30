// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Cashflow",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "CashflowCore", targets: ["CashflowCore"]),
        .executable(name: "Cashflow", targets: ["Cashflow"]),
    ],
    targets: [
        .target(
            name: "CashflowCore",
            path: "Sources/CashflowCore"
        ),
        .executableTarget(
            name: "Cashflow",
            dependencies: ["CashflowCore"],
            path: "Sources/Cashflow",
            resources: [
                .copy("Resources/Logos")
            ]
        ),
        .testTarget(
            name: "CashflowCoreTests",
            dependencies: ["CashflowCore"],
            path: "Tests/CashflowCoreTests"
        ),
        .testTarget(
            name: "CashflowTests",
            dependencies: ["Cashflow"],
            path: "Tests/CashflowTests"
        ),
    ]
)
