import SwiftUI

@main
struct BombDodgeApp: App {
    @State private var ads = AdsManager()

    init() {
        LaunchOptions.resetIfAsked()
    }

    var body: some Scene {
        WindowGroup {
            MapView()
                .preferredColorScheme(.light)
                .environment(ads)
                .task {
                    // 첫 화면이 자리 잡은 뒤 추적 허용을 묻고 광고 SDK를 시작한다
                    try? await Task.sleep(for: .seconds(1))
                    ads.startAfterTrackingPrompt()
                }
        }
    }
}
