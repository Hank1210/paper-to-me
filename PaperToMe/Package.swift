// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "PaperToMe",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ScanCore", targets: ["ScanCore"]),
        .executable(name: "PaperToMeApp", targets: ["PaperToMeApp"]),
    ],
    dependencies: [
        // Gemeinsamer Code mit PDF to me (Lokalisierung, Texterkennung, Textebene).
        // Lokal mitentwickeln: swift package edit doc-kit --path ../../doc-kit
        .package(url: "https://github.com/Hank1210/doc-kit.git", from: "1.0.0"),
        // Gemeinsames Fenster-Gerüst der to-me-Apps.
        // Lokal mitentwickeln: swift package edit to-me-kit --path ../../to-me-kit
        .package(url: "https://github.com/Hank1210/to-me-kit.git", from: "1.0.1"),
    ],
    targets: [
        // Die gesamte Logik, testbar und ohne Oberfläche.
        // FoundationModels (Apples Sprachmodell, M7) gibt es erst ab macOS 26: schwach binden, damit die App
        // auch auf älteren Systemen startet. Genutzt wird es nur hinter `#available(macOS 27, *)`.
        .target(name: "ScanCore", dependencies: [.product(name: "DocKit", package: "doc-kit")], linkerSettings: [.unsafeFlags(["-Xlinker", "-weak_framework", "-Xlinker", "FoundationModels"])]),
        // SwiftUI-App, bleibt dünn.
        .executableTarget(name: "PaperToMeApp", dependencies: ["ScanCore", .product(name: "DocKit", package: "doc-kit"), .product(name: "ToMeKit", package: "to-me-kit")]),
        .testTarget(name: "PaperToMeAppTests", dependencies: ["PaperToMeApp", "ScanCore", .product(name: "DocKit", package: "doc-kit"), .product(name: "ToMeKit", package: "to-me-kit")]),
        .testTarget(name: "ScanCoreTests", dependencies: ["ScanCore", .product(name: "DocKit", package: "doc-kit")]),
    ]
)
