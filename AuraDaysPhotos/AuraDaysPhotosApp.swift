import SwiftUI

@main
@MainActor
struct AuraDaysPhotosApp: App {
    @StateObject private var store = AuraStore()
    @AppStorage("aura.appearance") private var appearance = "light"
    private var colorScheme: ColorScheme? {
        switch appearance { case "light": return .light; case "dark": return .dark; default: return nil }
    }
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store).tint(Aura.violet).preferredColorScheme(colorScheme)
        }
    }
}
