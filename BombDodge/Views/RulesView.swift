import SwiftUI

struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    section("기본", [
                        "화면 아무 곳이나 누른 채 끌면 그 방향으로 움직입니다. 멀리 끌수록 빨라집니다.",
                        "칸에 경고가 뜨고 테두리가 가운데로 조여 들면 그 칸이 터집니다.",
                        "터지는 순간 그 칸에 서 있으면 목숨을 하나 잃습니다. 목숨은 3개입니다.",
                        "맞은 직후에는 잠깐 깜빡이며 무적이 됩니다.",
                    ])
                    section("단계", [
                        "폭발 한 묶음을 버티면 다음 단계로 넘어갑니다.",
                        "단계가 오를수록 경고 시간이 짧아지고 새로운 패턴이 나옵니다.",
                        "10단계를 넘길 때마다 잃은 목숨이 하나 돌아옵니다.",
                        "통과한 단계 수가 기록입니다.",
                    ])
                    VStack(alignment: .leading, spacing: 10) {
                        Text("패턴")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(Theme.warn)
                        ForEach(BlastPattern.allCases, id: \.self) { pattern in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(pattern.label)
                                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                                    .foregroundStyle(Theme.text)
                                    .frame(width: 92, alignment: .leading)
                                Text(pattern.explanation)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.textSoft)
                            }
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background)
            .navigationTitle("규칙")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .tint(Theme.warn)
    }

    private func section(_ title: LocalizedStringKey, _ lines: [LocalizedStringKey]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.warn)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "•").foregroundStyle(Theme.textSoft)
                    Text(line).foregroundStyle(Theme.text)
                }
                .font(.subheadline)
            }
        }
    }
}

extension BlastPattern {
    var explanation: LocalizedStringKey {
        switch self {
        case .scatter: return "무작위 칸이 한꺼번에 터집니다."
        case .rows: return "가로줄이 한 줄 걸러 번갈아 터집니다."
        case .columns: return "세로줄이 한 줄 걸러 번갈아 터집니다."
        case .checker: return "체크무늬로 번갈아 터집니다."
        case .cross: return "내가 선 가로줄과 세로줄이 통째로 터집니다."
        case .sweep: return "한쪽 끝에서 줄이 차례로 밀려옵니다. 터진 뒤쪽으로 넘어가세요."
        case .ring: return "바깥에서 조여 오거나 가운데에서 퍼져 나갑니다."
        case .chase: return "내 둘레가 계속 터집니다. 멈추지 마세요."
        case .slalom: return "줄마다 뚫린 틈을 따라 빠져나가세요."
        case .islands: return "몇 칸만 남기고 전부 터집니다. 안전한 칸으로 달리세요."
        }
    }
}
