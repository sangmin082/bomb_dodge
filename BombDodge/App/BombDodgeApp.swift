import SwiftUI

@main
struct BombDodgeApp: App {
    init() {
        LaunchOptions.resetIfAsked()
    }

    var body: some Scene {
        WindowGroup {
            MapView()
                .preferredColorScheme(.light)
        }
    }
}
