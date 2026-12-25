// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "mergesort-Bodega",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Bodega", targets: ["Bodega"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1321", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main", traits: ["Foundation"]),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/sqlite", branch: "main"),
    ],
    targets: [
        .target(
            name: "Bodega",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "IETF RFC 1321", package: "ietf-rfc-1321"),
                .product(name: "JSON", package: "json"),
                .product(name: "JSON Foundation Integration", package: "json"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "SQLite Handle", package: "sqlite"),
                .product(name: "SQLite Handle Error", package: "sqlite"),
            ]
        ),
        .testTarget(
            name: "BodegaTests",
            dependencies: [.target(name: "Bodega")]
        ),
        .testTarget(
            name: "Bodega Fork Tests",
            dependencies: [
                .target(name: "Bodega"),
                .product(name: "SQLite Handle", package: "sqlite"),
                .product(name: "SQLite Handle Error", package: "sqlite"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
