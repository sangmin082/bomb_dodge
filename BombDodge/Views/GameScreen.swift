import SwiftUI

/// 게임 화면: 위에 단계·목숨, 가운데 판. 화면 아무 곳이나 끌면 그 자리가 조이스틱이 된다.
struct GameScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = GameModel()
    @State private var stickOrigin: CGPoint?
    @State private var stickOffset = CGSize.zero

    /// 이만큼 끌면 최고 속도
    private let stickRadius: CGFloat = 46

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 14) {
                hud
                BoardView(model: model)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Theme.board).padding(-6))
                    .modifier(Shake(animatableData: CGFloat(model.hitCount)))
                    .animation(.linear(duration: 0.35), value: model.hitCount)
                    .padding(.horizontal, 6)
                Text("화면 아무 곳이나 끌어서 움직이세요")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSoft)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            joystick

            if model.phase == .paused { pauseOverlay }
            if model.phase == .over { overOverlay }
        }
        .contentShape(Rectangle())
        .gesture(drag)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.pause() }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
    }

    // MARK: - 위쪽 정보

    private var hud: some View {
        HStack(alignment: .center) {
            Button {
                Haptics.tap()
                model.pause()
            } label: {
                Image(systemName: "pause.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.text)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.cell))
            }
            .accessibilityLabel("일시정지")
            .accessibilityIdentifier("pause")

            Spacer()

            VStack(spacing: 2) {
                Text("단계 \(model.level)")
                    .font(.system(.title2, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.text)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("level")
                Text(model.pattern.label)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .foregroundStyle(Theme.warn)
            }
            .animation(.snappy, value: model.level)

            Spacer()

            HStack(spacing: 4) {
                ForEach(0..<Game.maxLives, id: \.self) { index in
                    Image(systemName: index < model.lives ? "heart.fill" : "heart")
                        .foregroundStyle(index < model.lives ? Theme.danger : Theme.textSoft)
                }
            }
            .font(.title3)
            .frame(minWidth: 44, alignment: .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("목숨 \(model.lives)")
            .accessibilityIdentifier("lives")
        }
    }

    // MARK: - 조이스틱

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard model.phase == .playing else { return }
                stickOrigin = value.startLocation
                let dx = value.translation.width / stickRadius
                let dy = value.translation.height / stickRadius
                let vector = Vec(x: Double(dx), y: Double(dy)).clamped
                stickOffset = CGSize(width: CGFloat(vector.x) * stickRadius, height: CGFloat(vector.y) * stickRadius)
                model.input = vector
            }
            .onEnded { _ in
                stickOrigin = nil
                stickOffset = .zero
                model.input = .zero
            }
    }

    @ViewBuilder
    private var joystick: some View {
        if let origin = stickOrigin, model.phase == .playing {
            ZStack {
                Circle()
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 2)
                    .background(Circle().fill(Color.white.opacity(0.06)))
                    .frame(width: stickRadius * 2.4, height: stickRadius * 2.4)
                Circle()
                    .fill(Theme.player.opacity(0.55))
                    .frame(width: 44, height: 44)
                    .offset(stickOffset)
            }
            .position(origin)
            .allowsHitTesting(false)
        }
    }

    // MARK: - 덮개 화면

    private var pauseOverlay: some View {
        overlayCard {
            Text("일시정지")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .foregroundStyle(Theme.text)
            Button("계속하기") {
                Haptics.tap()
                model.resume()
            }
            .buttonStyle(ArcadeButtonStyle(filled: true))
            .accessibilityIdentifier("resume")
            Button("그만하기") { dismiss() }
                .buttonStyle(ArcadeButtonStyle())
        }
    }

    private var overOverlay: some View {
        overlayCard {
            Text(model.isNewBest ? LocalizedStringKey("새 기록!") : LocalizedStringKey("게임 오버"))
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .foregroundStyle(model.isNewBest ? Theme.warn : Theme.text)
                .accessibilityIdentifier("over-title")
            HStack(spacing: 28) {
                stat("통과한 단계", model.cleared)
                stat("최고 기록", Records.best)
            }
            .padding(.vertical, 6)
            Button("다시 하기") {
                Haptics.tap()
                model.restart()
            }
            .buttonStyle(ArcadeButtonStyle(filled: true))
            .accessibilityIdentifier("retry")
            Button("처음으로") { dismiss() }
                .buttonStyle(ArcadeButtonStyle())
        }
    }

    private func stat(_ title: LocalizedStringKey, _ value: Int) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(Theme.textSoft)
            Text("\(value)")
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.text)
        }
    }

    private func overlayCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                content()
            }
            .padding(24)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: 22).fill(Theme.board)
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.hairline, lineWidth: 1)))
            .padding(24)
        }
        .transition(.opacity)
    }
}
