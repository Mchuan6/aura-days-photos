import SwiftUI

/// 奥拉时光 Aura Days & Photos — App 入口
/// iOS 18+ / SwiftUI / 零第三方依赖
/// 白底 + Hyper-Glass（超透水晶玻璃）是全 App 唯一的视觉语言。
@main
struct AuraDaysPhotosApp: App {
    @StateObject private var store = AuraStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.light) // 白底规范：强制浅色，避免系统深色打乱玻璃
        }
    }
}
