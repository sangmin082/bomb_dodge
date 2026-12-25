import SwiftUI

/// 첫 화면: 제목, 시범 플레이, 최고 기록, 시작.
struct HomeView: View {
    @State private var demo = GameModel(demo: true)
    @State private var playing = false
    @State private var showRules = false
    @State private var best = Records.best
    @AppStorage("settings.haptics") private var haptics = true

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("폭탄 피하기")
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.text)
                    Text("경고가 뜬 칸을 피해 끝까지 살아남으세요")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSoft)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 12)

                BoardView(model: demo)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Theme.board).padding(-6))
                    .padding(6)
                    .frame(maxHeight: 380)
                    .allowsHitTesting(false)

                HStack(spacing: 8) {
                    Image(systemName: "trophy.fill")
                        .foregroundStyle(Theme.warn)
                    Text("최고 기록")
                        .foregroundStyle(Theme.textSoft)
                    Text("\(best)")
                        .font(.system(.title3, design: .rounded, weight: .heavy))
                        .foregroundStyle(Theme.text)
                        .accessibilityIdentifier("best")
                }
                .font(.subheadline)

                Spacer(minLength: 0)

                Button("시작") {
                    Haptics.tap()
                    playing = true
                }
                .buttonStyle(ArcadeButtonStyle(filled: true))
                .accessibilityIdentifier("play")

                HStack(spacing: 12) {
                    Button("규칙") { showRules = true }
                        .buttonStyle(ArcadeButtonStyle())
                        .accessibilityIdentifier("rules")
                    Button {
                        haptics.toggle()
                        Haptics.tap()
                    } label: {
                        Label(haptics ? LocalizedStringKey("진동 켜짐") : LocalizedStringKey("진동 꺼짐"),
                              systemImage: haptics ? "iphone.radiowaves.left.and.right" : "iphone.slash")
                    }
                    .buttonStyle(ArcadeButtonStyle())
                    .accessibilityIdentifier("haptics")
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .onAppear { demo.start() }
        .onChange(of: playing) { _, isPlaying in
            if isPlaying { demo.stop() }
        }
        .fullScreenCover(isPresented: $playing, onDismiss: {
            best = Records.best
            demo.start()
        }) {
            GameScreen()
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showRules) {
            RulesView()
                .preferredColorScheme(.dark)
        }
    }
}
