import SwiftUI

@main
@MainActor
struct AuraDaysPhotosApp: App {
    @StateObject private var store = AuraStore()
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store).tint(Aura.sea).preferredColorScheme(.light)
        }
    }
}
