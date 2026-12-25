// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SzzpectTrackpad",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SzzpectTrackpad", targets: ["SzzpectTrackpad"])
    ],
    targets: [
        .executableTarget(
            name: "SzzpectTrackpad",
            path: "Sources/SzzpectTrackpad",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
