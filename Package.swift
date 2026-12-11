// swift-tools-version: 5.9
import PackageDescription

// Foundation-only regression tests run on Linux and macOS, without an iOS SDK.
let package = Package(
    name: "AuraCore",
    platforms: [.macOS(.v13)],
    products: [.library(name: "AuraCore", targets: ["AuraCore"])],
    targets: [
        .target(name: "AuraCore", path: "AuraDaysPhotos", exclude: [
            "AIEditView.swift", "AIService.swift", "AddEventView.swift", "AlbumView.swift", "AuraDaysPhotosApp.swift",
            "ContentView.swift", "EventDetailView.swift", "HomeView.swift", "ImageStore.swift", "Store.swift",
            "Theme.swift", "NotificationService.swift", "PhotoRenderer.swift", "Info.plist", "Assets.xcassets"
        ], sources: ["Models.swift"]),
        .testTarget(name: "AuraCoreTests", dependencies: ["AuraCore"])
    ]
)
