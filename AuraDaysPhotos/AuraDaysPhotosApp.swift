import SwiftUI

@main
@MainActor
struct AuraDaysPhotosApp: App {
    @StateObject private var store = AuraStore()
    @StateObject private var account = AuthStore()
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store).environmentObject(account).tint(Aura.sea).preferredColorScheme(.light)
        }
    }
}
