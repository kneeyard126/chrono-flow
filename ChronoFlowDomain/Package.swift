// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "ChronoFlowDomain",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ChronoFlowDomain",
            targets: ["ChronoFlowDomain"]
        )
    ],
    targets: [
        .target(
            name: "ChronoFlowDomain"
        ),
        .testTarget(
            name: "ChronoFlowDomainTests",
            dependencies: ["ChronoFlowDomain"]
        )
    ]
)
