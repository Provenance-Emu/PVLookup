// swift-tools-version:6.0
import Foundation
import PackageDescription

// Game metadata and artwork lookup over SQLite databases (libretrodb, OpenVGDB,
// TheGamesDB, ShiraGame, the libretro cheat database), shared by Provenance,
// iFly and iCube.
//
// The package ships NO database bytes. The databases are assets on this repo's
// `databases-YYYY-MM-DD` releases; each app fetches the ones it wants
// (Scripts/fetch-lookup-databases.sh + a databases.lock.json) into its own
// bundle. See README.md and `LookupDatabases`.
//
// Like PVSystems, this must not depend on any package an app keeps in its own
// tree (e.g. Provenance's PVLogging): logging goes through `PVLookupLog`.

// A version tag resolves to the prebuilt XCFrameworks from that tag's GitHub release;
// `main` always builds from source. The release workflow fills this in on the tagged
// commit only, so it stays `nil` on every branch.
// Set PV_BUILD_FROM_SOURCE=1 to build a tagged version from source instead.
let binaryRelease: (version: String, checksums: [String: String])? = ("1.2.3", ["LibretroCheatDB": "837e6560452fe3e3c69117cf2f0e948b2d7ee87b4df55fffdb0b8607a8ee5cda", "OpenVGDB": "e34ca62e9d03a0875139a0176af0abb83f5666bcf22b2161bba996289a684c09", "PVLookup": "abeb7cfd8ba39f7c4a81477dce0c0337abeba6fb4473c015405f710941fc651c", "PVLookupLogging": "1eeb592e11cd7b6874fe62d3fe80e082797fc74d563ae5767776be66504b95b5", "PVLookupTypes": "9d350f4f0284c1eaa23cb0de959aaf85a8ad5b88b3c2df2c326948479d582ddd", "PVSQLiteDatabase": "996d6790ad7e2ac30bc3cc686eeeb216d4b5cbc463342560ddfb13e6fd46ca5c", "ROMMetadataProvider": "8b622989e3ba59d32838365210a4513dfc6b92cb240a43b7b749f30a83233648", "ShiraGame": "b0b27332278cd899dbc09266d63d94f93447a4184552d893c7f838cbf78b8a09", "TheGamesDB": "a4ee1c2b5b22680f63c18fbfb331d869e1d88e8fcfe61ce98aa9c7a1a525365d", "libretrodb": "f7ef4b058a991d98485c6e5250848db76200239c6de082d034c685d70f34f023"])

let environment = ProcessInfo.processInfo.environment
let buildFromSource = binaryRelease == nil || environment["PV_BUILD_FROM_SOURCE"] != nil
// The release workflow builds the frameworks it publishes from dynamic products, one
// module at a time, and names the ones already built so later modules link them
// instead of compiling them in again.
let buildingRelease = environment["PV_XCFRAMEWORK_BUILD"] != nil
let libraryType: Product.Library.LibraryType? = buildingRelease ? .dynamic : nil
let prebuilt = Set((environment["PV_XCFRAMEWORK_PREBUILT"] ?? "").split(separator: " ").map(String.init))

let module: (Target) -> Target = { source in
    prebuilt.contains(source.name)
        ? .binaryTarget(name: source.name, path: ".xcframework-build/\(source.name).xcframework")
        : source
}
// A product made only of a prebuilt framework cannot ask for a linkage type.
let libraryTypeFor: (String) -> Product.Library.LibraryType? = { module in
    prebuilt.contains(module) ? nil : libraryType
}

// The released modules, in dependency order (the order the release workflow builds them).
let releasedModules = [
    "PVLookupLogging", "PVLookupTypes", "ROMMetadataProvider", "PVSQLiteDatabase", "TheGamesDB",
    "libretrodb", "OpenVGDB", "ShiraGame", "LibretroCheatDB", "PVLookup"
]

// What the modules share with the apps: one prebuilt copy each. A prebuilt module does not
// pass its dependencies on, so every module that imports another names all three.
let shared: [Target.Dependency] = [
    .product(name: "PVSystems", package: "PVSystems"),
    .product(name: "SQLite", package: "PVDependencies"),
    .product(name: "ZIPFoundation", package: "PVDependencies")
]
// ShiraGame uses Lighter for its generated schema. OpenVGDB queries PVSQLiteDatabase directly.
let lighter: Target.Dependency = .product(name: "Lighter", package: "Lighter")
let crypto: Target.Dependency = .product(name: "Crypto", package: "swift-crypto")

let sourceTargets: [Target] = [
    module(.target(name: "PVLookupLogging")),
    module(.target(name: "PVLookupTypes", dependencies: ["PVLookupLogging"] + shared)),
    module(.target(name: "ROMMetadataProvider", dependencies: ["PVLookupTypes", "PVLookupLogging"] + shared)),
    module(.target(name: "PVSQLiteDatabase", dependencies: ["PVLookupLogging"] + shared)),
    module(.target(
        name: "TheGamesDB",
        dependencies: ["PVLookupLogging", "PVSQLiteDatabase", "PVLookupTypes", "ROMMetadataProvider", crypto] + shared,
        exclude: ["Resources"]
    )),
    module(.target(
        name: "libretrodb",
        dependencies: ["PVLookupLogging", "PVSQLiteDatabase", "PVLookupTypes", "ROMMetadataProvider"] + shared,
        exclude: ["Resources"]
    )),
    module(.target(
        name: "OpenVGDB",
        dependencies: ["PVLookupLogging", "PVSQLiteDatabase", "PVLookupTypes", "ROMMetadataProvider"] + shared,
        exclude: ["Resources", "swiftgen.yml"]
    )),
    module(.target(
        name: "ShiraGame",
        dependencies: ["PVLookupLogging", "ROMMetadataProvider", "PVSQLiteDatabase", "PVLookupTypes", lighter] + shared,
        exclude: ["Resources", "swiftgen.yml"]
    )),
    module(.target(
        name: "LibretroCheatDB",
        dependencies: ["PVLookupLogging", "PVSQLiteDatabase"] + shared,
        exclude: ["Resources"]
    )),
    module(.target(
        name: "PVLookup",
        dependencies: [
            "PVLookupLogging", "OpenVGDB", "ROMMetadataProvider", "PVLookupTypes", "libretrodb", "ShiraGame",
            "TheGamesDB", "PVSQLiteDatabase"
        ] + shared
    ))
] + (buildingRelease ? [] : [
    .target(
        name: "PVLookupTestSupport",
        dependencies: ["PVSQLiteDatabase"],
        path: "Sources/PVLookupTestSupport"
    ),
    .testTarget(
        name: "PVLookupTests",
        dependencies: ["PVLookup", "PVLookupLogging", "PVSystems", "PVSQLiteDatabase", "PVLookupTestSupport"]
    ),
    .testTarget(
        name: "TheGamesDBTests",
        dependencies: ["TheGamesDB", "PVLookup", "PVLookupLogging", "PVLookupTestSupport"]
    ),
    .testTarget(
        name: "LibretroCheatDBTests",
        dependencies: ["LibretroCheatDB", "PVLookupLogging", "PVLookupTestSupport"]
    ),
    .testTarget(
        name: "PVSQLiteDatabaseTests",
        dependencies: [
            "PVSQLiteDatabase",
            .product(name: "ZIPFoundation", package: "PVDependencies")
        ]
    )
])

let binaryTargets: [Target] = binaryRelease.map { release in
    release.checksums.sorted { $0.key < $1.key }.map { module, checksum in
        .binaryTarget(
            name: module,
            url: "https://github.com/Provenance-Emu/PVLookup/releases/download/\(release.version)/\(module).xcframework.zip",
            checksum: checksum
        )
    } + [
        // What the prebuilt frameworks link against.
        .target(name: "PVLookupDependencies", dependencies: shared, path: "Sources/BinaryDependencies")
    ]
} ?? []

// `PVLookupTypes` and `TheGamesDB` are not products: apps import them through `PVLookup`.
let sourceProducts: [Product] = buildingRelease
    ? releasedModules.map { .library(name: $0, type: libraryTypeFor($0), targets: [$0]) }
    : [
        .library(name: "PVLookup", targets: ["PVLookup"]),
        .library(name: "PVLookup-Static", type: .static, targets: ["PVLookup"]),
        .library(name: "PVLookup-Dynamic", type: .dynamic, targets: ["PVLookup"]),
        .library(name: "LibretroCheatDB", targets: ["LibretroCheatDB"]),
        .library(name: "libretrodb", targets: ["libretrodb"])
    ]
// Every product carries all ten frameworks: they are small and link each other.
let binaryProducts: [Product] = ["PVLookup", "PVLookup-Static", "PVLookup-Dynamic", "LibretroCheatDB", "libretrodb"].map {
    .library(name: $0, targets: releasedModules + ["PVLookupDependencies"])
}

let package = Package(
    name: "PVLookup",
    platforms: [
        .iOS(.v17),
        .tvOS(.v17),
        .watchOS(.v9),
        .macOS(.v14),
        .macCatalyst(.v17),
        .visionOS(.v1)
    ],
    // Product names are the same in both modes, so consumers never change.
    products: buildFromSource ? sourceProducts : binaryProducts,
    dependencies: [
        // SystemIdentifier is @frozen. The release build and its consumers must agree on
        // its case layout, including the discriminator for Optional.none.
        .package(url: "https://github.com/Provenance-Emu/PVSystems.git", exact: "1.0.5"),
        // Prebuilt SQLite.swift and ZIPFoundation, shared with the apps. A graph cannot
        // hold these and the upstream packages at once.
        .package(url: "https://github.com/Provenance-Emu/PVDependencies.git", .upToNextMajor(from: "1.0.0"))
    ] + (buildFromSource ? [
        .package(url: "https://github.com/apple/swift-crypto.git", from: "3.0.0"),
        // 1.0.1 is the first Lighter that compiles with library evolution.
        .package(url: "https://github.com/JoeMatt/Lighter.git", from: "1.0.1")
    ] : []),
    targets: buildFromSource ? sourceTargets : binaryTargets,
    swiftLanguageModes: [.v5, .v6]
)
