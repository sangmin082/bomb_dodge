import SwiftUI

/// 앱 전역 팔레트 — 굵은 먹선과 밝은 색의 만화풍.
enum Theme {
    static let ink = Color(red: 0.169, green: 0.129, blue: 0.251)
    static let inkSoft = Color(red: 0.169, green: 0.129, blue: 0.251).opacity(0.6)
    static let cream = Color(red: 1.0, green: 0.965, blue: 0.878)
    static let paper = Color(red: 1.0, green: 0.988, blue: 0.953)
    static let yellow = Color(red: 1.0, green: 0.788, blue: 0.235)
    static let yellowDeep = Color(red: 0.89, green: 0.61, blue: 0.09)
    static let red = Color(red: 1.0, green: 0.302, blue: 0.427)
    static let sky = Color(red: 0.298, green: 0.788, blue: 0.941)

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }
}

/// 스테이지 10개씩 묶은 세계. 타일과 배경 색이 다르다.
struct World {
    let index: Int
    let name: LocalizedStringKey
    /// 폭발 구간 타일 (밝은 칸, 어두운 칸)
    let tile: (Color, Color)
    /// 안전지대 타일
    let safe: (Color, Color)
    /// 타일 아랫변 그림자와 길 밖 배경
    let edge: Color
    let background: Color

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let all: [World] = [
        World(index: 0, name: "풀밭", tile: (rgb(0x8ED16F), rgb(0x7FC663)), safe: (rgb(0xF6E7B8), rgb(0xEFDDA6)),
              edge: rgb(0x4E9A4A), background: rgb(0x5DAE55)),
        World(index: 1, name: "사막", tile: (rgb(0xF2CF7A), rgb(0xEBC46A)), safe: (rgb(0xFFF3D6), rgb(0xF8E8C2)),
              edge: rgb(0xC08A3E), background: rgb(0xD9A657)),
        World(index: 2, name: "설원", tile: (rgb(0xD6EEFA), rgb(0xC4E4F5)), safe: (rgb(0xFFFFFF), rgb(0xF0F7FB)),
              edge: rgb(0x7FB0D0), background: rgb(0x9CCAE6)),
        World(index: 3, name: "용암 동굴", tile: (rgb(0x7A5C58), rgb(0x6E514E)), safe: (rgb(0xB79A86), rgb(0xAA8E7B)),
              edge: rgb(0x3A2625), background: rgb(0x4A302E)),
        World(index: 4, name: "밤의 도시", tile: (rgb(0x5D6A96), rgb(0x535F89)), safe: (rgb(0x9AA5CC), rgb(0x8E99C1)),
              edge: rgb(0x262D52), background: rgb(0x323A66)),
        World(index: 5, name: "우주 정거장", tile: (rgb(0x8570C4), rgb(0x7965B8)), safe: (rgb(0xC3B6EA), rgb(0xB7A9E0)),
              edge: rgb(0x2B2152), background: rgb(0x3A2D6B)),
    ]

    static func of(stage: Int) -> World {
        all[min(all.count - 1, max(0, (stage - 1) / Course.stagesPerWorld))]
    }
}

/// 먹선 테두리에 아래로 두께가 있는 만화풍 버튼
struct ChunkyButtonStyle: ButtonStyle {
    var fill = Theme.yellow
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        let depth: CGFloat = configuration.isPressed ? 1 : 5
        return configuration.label
            .font(Theme.title(compact ? 16 : 20))
            .foregroundStyle(Theme.ink)
            .padding(.vertical, compact ? 9 : 13)
            .padding(.horizontal, compact ? 14 : 18)
            .frame(maxWidth: compact ? nil : .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(fill)
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.ink, lineWidth: 3))
            )
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.ink).offset(y: depth))
            .offset(y: 5 - depth)
    }
}

/// 먹선 테두리의 종이 카드
struct PaperCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Theme.paper)
                    .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.ink, lineWidth: 3))
            )
            .background(RoundedRectangle(cornerRadius: 24).fill(Theme.ink).offset(y: 6))
    }
}

/// 맞았을 때 판을 좌우로 흔든다.
struct Shake: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// 별 세 개 (채운 것과 빈 것)
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: size * 0.08) {
            ForEach(0..<3, id: \.self) { index in
                Image(index < stars ? "star_on" : "star_off")
                    .resizable()
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}
