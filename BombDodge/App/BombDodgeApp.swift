import SwiftUI

@main
struct BombDodgeApp: App {
    var body: some Scene {
        WindowGroup {
            MapView()
                .preferredColorScheme(.light)
        }
    }
}
