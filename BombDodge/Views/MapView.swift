import SwiftUI

/// 고른 스테이지 (fullScreenCover용)
private struct StagePick: Identifiable {
    let mode: GameModel.Mode

    init(stage: Int) { mode = .stage(stage) }
    init(daily day: Int) { mode = .daily(day) }

    var id: Int {
        switch mode {
        case .stage(let stage): return stage
        case .daily(let day): return -day
        }
    }
}

/// 첫 화면: 스테이지 지도. 세계마다 구불구불한 길에 스테이지 10개가 놓이고, 아래에서 위로 올라간다.
struct MapView: View {
    @State private var pick: StagePick?
    @State private var showRules = false
    /// 게임에서 돌아올 때마다 기록을 다시 읽는다.
    @State private var current = StageProgress.current
    @State private var totalStars = StageProgress.totalStars
    @State private var dailyStars = DailyChallenge.stars(DailyChallenge.today)
    @State private var dailyStreak = DailyChallenge.streak
    @AppStorage("settings.haptics") private var haptics = true

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        // 1스테이지가 맨 아래, 위로 올라갈수록 뒤 스테이지
                        ForEach(World.all.reversed(), id: \.index) { world in
                            WorldSection(world: world, current: current) { stage in
                                Haptics.tap()
                                pick = StagePick(stage: stage)
                            }
                        }
                    }
                    .padding(.bottom, 110)
                }
                .defaultScrollAnchor(.bottom)
                .onAppear {
                    // 처음에는 맨 아래(1스테이지)가 그대로 보인다.
                    if current > 3 { reader.scrollTo("stage-\(current)", anchor: .center) }
                }
                .onChange(of: current) { _, stage in
                    withAnimation { reader.scrollTo("stage-\(stage)", anchor: .center) }
                }
            }
            .overlay(alignment: .bottom) {
                Button {
                    Haptics.tap()
                    pick = StagePick(stage: current)
                } label: {
                    Text("스테이지 \(current) 시작")
                }
                .buttonStyle(ChunkyButtonStyle())
                .accessibilityIdentifier("play")
                .padding(.horizontal, 48)
                .padding(.bottom, 14)
                .padding(.top, 34)
                .frame(maxWidth: .infinity)
                .background(
                    // 버튼 뒤로 지도가 서서히 가려진다.
                    LinearGradient(colors: [Theme.cream.opacity(0), Theme.cream.opacity(0.92)], startPoint: .top, endPoint: .center)
                        .allowsHitTesting(false)
                )
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { BannerSlot() }
        .background(Theme.cream.ignoresSafeArea())
        .fullScreenCover(item: $pick, onDismiss: {
            current = StageProgress.current
            totalStars = StageProgress.totalStars
            dailyStars = DailyChallenge.stars(DailyChallenge.today)
            dailyStreak = DailyChallenge.streak
        }) { pick in
            GameScreen(mode: pick.mode)
        }
        .sheet(isPresented: $showRules) {
            RulesView()
        }
    }

    /// 위쪽에 고정된 바: 제목, 모은 별, 규칙·진동
    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image("player").resizable().frame(width: 52, height: 52)
                Text("폭탄 피하기")
                    .font(Theme.title(32))
                    .foregroundStyle(Theme.ink)
                Image("bomb").resizable().frame(width: 40, height: 40).rotationEffect(.degrees(10))
            }

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image("star_on").resizable().frame(width: 22, height: 22)
                    Text(verbatim: "\(totalStars) / \(Course.stageCount * 3)")
                        .font(Theme.title(16))
                        .foregroundStyle(Theme.ink)
                }
                .padding(.vertical, 9)
                .padding(.horizontal, 14)
                .background(Capsule().fill(Theme.paper).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3)))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("별 \(totalStars)")
                .accessibilityIdentifier("total-stars")

                Button("규칙") { showRules = true }
                    .buttonStyle(ChunkyButtonStyle(fill: Theme.paper, compact: true))
                    .accessibilityIdentifier("rules")

                Button {
                    haptics.toggle()
                    Haptics.tap()
                } label: {
                    Image(systemName: haptics ? "iphone.radiowaves.left.and.right" : "iphone.slash")
                }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.paper, compact: true))
                .accessibilityLabel(haptics ? LocalizedStringKey("진동 켜짐") : LocalizedStringKey("진동 꺼짐"))
                .accessibilityIdentifier("haptics")
            }

            dailyButton
                .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .padding(.bottom, 16)
        .background(Theme.cream)
    }

    /// 오늘의 피하기: 날마다 하나씩 나오는 어려운 길
    private var dailyButton: some View {
        Button {
            Haptics.tap()
            pick = StagePick(daily: DailyChallenge.today)
        } label: {
            HStack(spacing: 10) {
                Image("bomb").resizable().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("오늘의 피하기")
                        .font(Theme.title(18))
                    Text(dailyStars > 0 ? LocalizedStringKey("오늘은 깼어요! 연속 \(dailyStreak)일") : LocalizedStringKey("날마다 새로운 어려운 길"))
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .opacity(0.7)
                }
                Spacer(minLength: 4)
                StarRow(stars: dailyStars, size: 22)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChunkyButtonStyle(fill: Theme.sky))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("오늘의 피하기, 별 \(dailyStars)")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("daily")
    }
}

/// 세계 하나: 이름표와 스테이지 10개가 놓인 길
private struct WorldSection: View {
    let world: World
    let current: Int
    let onPick: (Int) -> Void

    private let spacing: CGFloat = 96
    /// 길이 좌우로 굽는 모양 (너비에 대한 비율)
    private let bends: [CGFloat] = [0.5, 0.72, 0.8, 0.62, 0.38, 0.2, 0.28, 0.5, 0.72, 0.5]

    private var stages: [Int] {
        Array((world.index * Course.stagesPerWorld + 1)...((world.index + 1) * Course.stagesPerWorld))
    }

    private var earned: Int { stages.reduce(0) { $0 + StageProgress.stars($1) } }

    private var height: CGFloat { 56 + CGFloat(stages.count - 1) * spacing + 76 }

    /// 첫 스테이지가 맨 아래, 위로 올라간다.
    private func point(_ index: Int, width: CGFloat) -> CGPoint {
        CGPoint(x: width * bends[index % bends.count], y: height - 76 - CGFloat(index) * spacing)
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack {
                    // 길가 장식: 길이 굽은 반대쪽에 놓는다.
                    ForEach(0..<stages.count, id: \.self) { index in
                        let onLeft = bends[index % bends.count] >= 0.5
                        let inset = width * (0.1 + 0.06 * CGFloat(index % 3))
                        Image("decor_\(world.index)")
                            .resizable()
                            .frame(width: 60, height: 60)
                            .position(x: onLeft ? inset : width - inset,
                                      y: point(index, width: width).y + (index % 2 == 0 ? -22 : 24))
                    }
                    .accessibilityHidden(true)

                    // 길
                    Path { path in
                        path.move(to: point(0, width: width))
                        for index in 1..<stages.count { path.addLine(to: point(index, width: width)) }
                    }
                    .stroke(world.safe.0, style: StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round))
                    Path { path in
                        path.move(to: point(0, width: width))
                        for index in 1..<stages.count { path.addLine(to: point(index, width: width)) }
                    }
                    .stroke(world.edge.opacity(0.55), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [2, 14]))

                    ForEach(Array(stages.enumerated()), id: \.element) { index, stage in
                        StageNode(stage: stage, stars: StageProgress.stars(stage), isCurrent: stage == current,
                                  isLocked: stage > current, tint: world.tile.0) {
                            onPick(stage)
                        }
                        .position(point(index, width: width))
                        .id("stage-\(stage)")
                    }
                }
            }
            .frame(height: height)
            .background(world.background)

            // 이름표는 세계 입구(아래쪽)에 둔다.
            HStack {
                Text(verbatim: "\(world.index + 1)")
                    .font(Theme.title(18))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.paper).overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2.5)))
                Text(world.name)
                    .font(Theme.title(22))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Image("star_on").resizable().frame(width: 20, height: 20)
                Text(verbatim: "\(earned) / \(stages.count * 3)")
                    .font(Theme.title(15))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(world.tile.0)
            .overlay(alignment: .top) { Theme.ink.frame(height: 3) }
            .overlay(alignment: .bottom) { Theme.ink.frame(height: 3) }
        }
    }
}

/// 지도 위의 스테이지 하나: 번호가 적힌 단추와 받은 별
private struct StageNode: View {
    let stage: Int
    let stars: Int
    let isCurrent: Bool
    let isLocked: Bool
    let tint: Color
    let action: () -> Void

    private var label: LocalizedStringKey {
        isLocked ? "스테이지 \(stage), 잠김" : "스테이지 \(stage), 별 \(stars)"
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Theme.ink).frame(width: 66, height: 66).offset(y: 5)
                Circle()
                    .fill(isLocked ? Color(white: 0.82) : (isCurrent ? Theme.yellow : Theme.paper))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3.5))
                    .frame(width: 66, height: 66)
                if isLocked {
                    Image("lock").resizable().frame(width: 30, height: 30)
                } else {
                    Text(verbatim: "\(stage)")
                        .font(Theme.title(26))
                        .foregroundStyle(Theme.ink)
                }
            }
            .overlay(alignment: .bottom) {
                if stars > 0 {
                    StarRow(stars: stars, size: 20)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.ink))
                        .offset(y: 20)
                }
            }
            .overlay(alignment: .topTrailing) {
                // 세계의 마지막(보스) 스테이지
                if stage % Course.stagesPerWorld == 0 {
                    Image("bomb").resizable().frame(width: 30, height: 30).offset(x: 10, y: -8)
                }
            }
            .overlay(alignment: .top) {
                if isCurrent {
                    // 지금 도전할 스테이지 위에서 주인공이 통통 뛴다.
                    TimelineView(.animation) { timeline in
                        let phase = timeline.date.timeIntervalSinceReferenceDate * 5
                        Image("player")
                            .resizable()
                            .frame(width: 46, height: 46)
                            .offset(y: -36 - 8 * abs(sin(phase)))
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .accessibilityLabel(label)
        .accessibilityIdentifier("node-\(stage)")
    }
}
