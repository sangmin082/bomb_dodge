import SwiftUI

/// 게임 화면: 위에 스테이지·목숨·진행 막대, 아래에 길.
struct GameScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AdsManager.self) private var ads
    @State private var model: GameModel

    init(stage: Int) {
        _model = State(initialValue: GameModel(stage: stage))
    }

    private var world: World { World.of(stage: model.stage) }

    var body: some View {
        ZStack {
            world.background.ignoresSafeArea()

            VStack(spacing: 0) {
                hud
                    .padding(.horizontal, 14)
                    .padding(.top, 6)
                    .padding(.bottom, 10)
                    .background(Theme.cream.ignoresSafeArea(edges: .top))
                    .overlay(alignment: .bottom) { Theme.ink.frame(height: 3) }

                BoardView(model: model)
                    .modifier(Shake(animatableData: CGFloat(model.hitCount)))
                    .animation(.linear(duration: 0.35), value: model.hitCount)
                    .overlay(alignment: .bottom) { hint }
                    .ignoresSafeArea(edges: .bottom)
            }

            if model.phase == .paused { pauseOverlay }
            if model.phase == .failed { failedOverlay }
            if model.phase == .cleared { clearedOverlay }
        }
        .animation(.easeOut(duration: 0.2), value: model.phase)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .onChange(of: model.phase) { _, phase in
            // 한 판이 끝날 때마다 센다 (전면 광고 빈도)
            if phase == .cleared || phase == .failed { ads.roundDidEnd() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.pause() }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }

    // MARK: - 위쪽 정보

    private var hud: some View {
        VStack(spacing: 8) {
            HStack(alignment: .center) {
                Button {
                    Haptics.tap()
                    model.pause()
                } label: {
                    Image(systemName: "pause.fill")
                }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.paper, compact: true))
                .accessibilityLabel("일시정지")
                .accessibilityIdentifier("pause")

                Spacer()

                VStack(spacing: 0) {
                    Text("스테이지 \(model.stage)")
                        .font(Theme.title(22))
                        .foregroundStyle(Theme.ink)
                        .accessibilityIdentifier("stage")
                    Text(world.name)
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .foregroundStyle(Theme.inkSoft)
                }

                Spacer()

                HStack(spacing: 3) {
                    ForEach(0..<Game.maxLives, id: \.self) { index in
                        Image(index < model.lives ? "heart_on" : "heart_off")
                            .resizable()
                            .frame(width: 26, height: 26)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("목숨 \(model.lives)")
                .accessibilityIdentifier("lives")
            }
            CourseProgressBar(model: model)
        }
    }

    @ViewBuilder
    private var hint: some View {
        if model.stage <= 2, !model.hasMoved, model.phase == .playing {
            Text("가고 싶은 칸을 누르세요. 깃발까지 가면 성공!")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 10)
                .padding(.horizontal, 16)
                .background(Capsule().fill(Theme.paper).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5)))
                .padding(.bottom, 44)
                .allowsHitTesting(false)
                .transition(.opacity)
        }
    }

    // MARK: - 덮개 화면

    private var pauseOverlay: some View {
        overlayCard {
            Text("일시정지")
                .font(Theme.title(32))
                .foregroundStyle(Theme.ink)
            Button("계속하기") {
                Haptics.tap()
                model.resume()
            }
            .buttonStyle(ChunkyButtonStyle())
            .accessibilityIdentifier("resume")
            Button("처음부터") {
                Haptics.tap()
                model.restart()
            }
            .buttonStyle(ChunkyButtonStyle(fill: Theme.paper))
            Button("지도로") { dismiss() }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.paper))
                .accessibilityIdentifier("to-map")
        }
    }

    private var failedOverlay: some View {
        overlayCard {
            Image("boom")
                .resizable()
                .frame(width: 96, height: 96)
            Text("펑! 실패")
                .font(Theme.title(32))
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("failed-title")
            Button("다시 하기") {
                Haptics.tap()
                model.restart()
                // 광고가 뜨면 새 판은 멈춘 채로 기다린다.
                if ads.maybeShowInterstitial() { model.pause() }
            }
            .buttonStyle(ChunkyButtonStyle())
            .accessibilityIdentifier("retry")
            Button("지도로") { dismiss() }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.paper))
        }
    }

    private var clearedOverlay: some View {
        overlayCard {
            Text("스테이지 \(model.stage) 성공!")
                .font(Theme.title(28))
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("cleared-title")
            StarRow(stars: model.stars, size: 64)
                .accessibilityElement()
                .accessibilityLabel("별 \(model.stars)")
                .accessibilityIdentifier("earned-stars")
            Text(model.stars == 3 ? LocalizedStringKey("한 번도 안 맞았어요!") : LocalizedStringKey("안 맞고 깨면 별 3개"))
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
            if model.hasNextStage {
                Button("다음 스테이지") {
                    Haptics.tap()
                    model.nextStage()
                    // 광고가 뜨면 새 판은 멈춘 채로 기다린다.
                    if ads.maybeShowInterstitial() { model.pause() }
                }
                .buttonStyle(ChunkyButtonStyle())
                .accessibilityIdentifier("next")
            }
            Button("다시 하기") {
                Haptics.tap()
                model.restart()
                // 광고가 뜨면 새 판은 멈춘 채로 기다린다.
                if ads.maybeShowInterstitial() { model.pause() }
            }
            .buttonStyle(ChunkyButtonStyle(fill: Theme.paper))
            Button("지도로") { dismiss() }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.paper))
        }
    }

    private func overlayCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Theme.ink.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                content()
            }
            .padding(24)
            .frame(maxWidth: 320)
            .modifier(PaperCard())
            .padding(24)
        }
        .transition(.opacity)
    }
}
