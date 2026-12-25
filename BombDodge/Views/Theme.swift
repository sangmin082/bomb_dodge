import SwiftUI

/// 앱 전역 팔레트 — 어두운 판 위에 호박색 경고와 청록색 주인공.
enum Theme {
    static let background = Color(red: 0.063, green: 0.075, blue: 0.110)
    static let board = Color(red: 0.098, green: 0.118, blue: 0.176)
    static let cell = Color(red: 0.145, green: 0.173, blue: 0.251)
    static let cellAlt = Color(red: 0.129, green: 0.153, blue: 0.224)
    static let warn = Color(red: 1.0, green: 0.69, blue: 0.13)
    static let danger = Color(red: 1.0, green: 0.30, blue: 0.30)
    static let player = Color(red: 0.30, green: 0.89, blue: 0.91)
    static let text = Color(red: 0.95, green: 0.96, blue: 0.97)
    static let textSoft = Color(red: 0.95, green: 0.96, blue: 0.97).opacity(0.6)
    static let hairline = Color.white.opacity(0.14)
}

/// 본문 버튼: 채운 것(주요 동작)과 테두리만 있는 것
struct ArcadeButtonStyle: ButtonStyle {
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.title3, design: .rounded, weight: .bold))
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.background : Theme.text)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(filled ? Theme.warn : Theme.cell)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.hairline, lineWidth: filled ? 0 : 1))
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// 맞았을 때 판을 좌우로 흔든다.
struct Shake: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// 엔진 타입의 화면 표기 (엔진은 UI·현지화와 분리되어 있음)
extension BlastPattern {
    var label: LocalizedStringKey {
        switch self {
        case .scatter: return "여기저기"
        case .rows: return "가로줄"
        case .columns: return "세로줄"
        case .checker: return "체크무늬"
        case .cross: return "십자 조준"
        case .sweep: return "밀물"
        case .ring: return "고리"
        case .chase: return "추격"
        case .slalom: return "틈새"
        case .islands: return "안전지대"
        }
    }
}
