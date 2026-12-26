import Foundation

/// 스테이지 진행 기록 — UserDefaults에 저장
enum StageProgress {
    private static var defaults: UserDefaults { .standard }

    private static func key(_ stage: Int) -> String { "stage.stars.\(stage)" }

    /// 스테이지에서 받은 별 (0이면 아직 못 깸)
    static func stars(_ stage: Int) -> Int {
        min(3, max(0, defaults.integer(forKey: key(stage))))
    }

    /// 지금 도전할 스테이지: 아직 못 깬 첫 스테이지 (다 깼으면 마지막)
    static var current: Int {
        (1...Course.stageCount).first { stars($0) == 0 } ?? Course.stageCount
    }

    static func isUnlocked(_ stage: Int) -> Bool { stage <= current }

    static var totalStars: Int {
        (1...Course.stageCount).reduce(0) { $0 + stars($1) }
    }

    /// 깬 기록을 남긴다. 별이 늘었으면 true.
    @discardableResult
    static func record(stage: Int, stars: Int) -> Bool {
        guard stars > StageProgress.stars(stage) else { return false }
        defaults.set(stars, forKey: key(stage))
        return true
    }
}

/// UI 테스트용 실행 인자: `-uiTestAutoPilot YES`(주인공이 스스로 간다), `-stage.stars.<n> <별>`(깬 기록 미리 넣기),
/// `-uiTestReset YES`(저장된 기록을 지우고 시작)
enum LaunchOptions {
    static var autoPilot: Bool { UserDefaults.standard.bool(forKey: "uiTestAutoPilot") }
    /// `-uiTestFreeRevive YES`: 광고 없이 이어하기 (UI 테스트용)
    static var freeRevive: Bool { UserDefaults.standard.bool(forKey: "uiTestFreeRevive") }

    /// 앞선 테스트가 남긴 기록을 지운다. 실행 인자로 넣은 기록은 저장소가 달라 그대로 남는다.
    static func resetIfAsked() {
        guard UserDefaults.standard.bool(forKey: "uiTestReset") else { return }
        for stage in 1...Course.stageCount {
            UserDefaults.standard.removeObject(forKey: "stage.stars.\(stage)")
        }
    }
}
