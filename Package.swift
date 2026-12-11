// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AuraCore",
    platforms: [.macOS(.v13)],
    products: [.library(name: "AuraCore", targets: ["AuraCore"])],
    targets: [
        .target(name: "AuraCore", path: "AuraDaysPhotos", exclude: ["AIEditView.swift", "AIService.swift", "AddEventView.swift", "AlbumView.swift", "Assets.xcassets", "AuraDaysPhotosApp.swift", "AuthStore.swift", "CapsuleViews.swift", "ContentView.swift", "EventDetailView.swift", "HomeView.swift", "ImageStore.swift", "Info.plist", "LoginView.swift", "NotificationService.swift", "PhotoRenderer.swift", "PlayView.swift", "PostcardComposer.swift", "ProfileEditorView.swift", "Store.swift", "Theme.swift"], sources: ["Models.swift", "AuthCore.swift", "PlayModels.swift"]),
        .testTarget(name: "AuraCoreTests", dependencies: ["AuraCore"])
    ]
)
