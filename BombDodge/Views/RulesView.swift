import SwiftUI

struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    section("player", "움직이기", [
                        "가고 싶은 칸을 누르면 그 칸까지 걸어갑니다.",
                        "누른 채 끌면 손가락을 따라갑니다.",
                        "벽은 지나갈 수 없습니다. 멀리 눌러도 벽을 돌아서 갑니다.",
                        "길을 따라 깃발까지 가면 성공입니다. 길은 통로에서 위·아래·왼쪽으로도 꺾입니다.",
                    ])
                    section("bomb", "폭탄", [
                        "폭탄이 놓인 칸은 둘레의 흰 고리가 다 줄어들면 터집니다.",
                        "터지는 순간 그 칸에 서 있으면 목숨을 하나 잃고, 마지막으로 지난 통로로 돌아갑니다.",
                        "폭탄은 방마다 정해진 박자로 되풀이됩니다. 통로에서 잠깐 지켜보고 박자를 읽으세요.",
                        "방과 방을 잇는 좁은 통로는 안전지대입니다. 여기서는 터지지 않습니다.",
                        "방 안의 밝은 칸(동그란 표시)은 안전 칸입니다. 절대 터지지 않으니 거기서 박자를 기다렸다가 다음 안전 칸으로 건너가세요.",
                    ])
                    section("star_on", "별", [
                        "목숨은 3개입니다. 다 잃으면 실패입니다.",
                        "실패해도 광고를 보면 마지막 통로에서 목숨 하나로 이어 할 수 있습니다(한 판에 한 번).",
                        "깼을 때 남은 목숨만큼 별을 받습니다. 한 번도 안 맞으면 별 3개!",
                        "스테이지를 깨면 다음 스테이지가 열립니다.",
                        "뒤로 갈수록 박자가 빨라지고, 두 가지 폭탄 패턴이 겹친 방이 나옵니다. 세계의 마지막 스테이지는 끝에 길고 겹친 보스 방이 있습니다.",
                    ])
                    section("bomb", "오늘의 피하기", [
                        "날마다 새로운 어려운 길이 하나 나옵니다. 누구에게나 같은 길입니다.",
                        "날마다 이어서 깨면 연속 일수가 올라갑니다.",
                    ])
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.cream)
            .navigationTitle("규칙")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .tint(Theme.ink)
    }

    private func section(_ image: String, _ title: LocalizedStringKey, _ lines: [LocalizedStringKey]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(image).resizable().frame(width: 40, height: 40)
                Text(title)
                    .font(Theme.title(22))
                    .foregroundStyle(Theme.ink)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "•").foregroundStyle(Theme.inkSoft)
                    Text(line).foregroundStyle(Theme.ink)
                }
                .font(.system(.subheadline, design: .rounded, weight: .medium))
            }
        }
    }
}
