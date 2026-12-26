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

/// 오늘의 피하기: 날마다 하나, 누구에게나 같은 길. 기록과 연속 일수를 UserDefaults에 둔다.
enum DailyChallenge {
    private static var defaults: UserDefaults { .standard }

    private static func number(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    /// 오늘 날짜 (yyyymmdd). UI 테스트에서는 `-uiTestDailyNumber <n>`로 고정한다.
    static var today: Int {
        let fixed = defaults.integer(forKey: "uiTestDailyNumber")
        return fixed > 0 ? fixed : number(Date())
    }

    private static var yesterday: Int {
        number(Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date())
    }

    /// 그날 받은 별 (0이면 아직 못 깸)
    static func stars(_ day: Int) -> Int {
        min(3, max(0, defaults.integer(forKey: "daily.stars.\(day)")))
    }

    /// 연속으로 깬 날 수. 어제도 오늘도 안 깼으면 끊긴다.
    static var streak: Int {
        let last = defaults.integer(forKey: "daily.lastDay")
        return last == today || last == yesterday ? defaults.integer(forKey: "daily.streak") : 0
    }

    static func record(day: Int, stars: Int) {
        if stars > DailyChallenge.stars(day) { defaults.set(stars, forKey: "daily.stars.\(day)") }
        let last = defaults.integer(forKey: "daily.lastDay")
        guard last != day else { return }
        defaults.set(last == yesterday ? defaults.integer(forKey: "daily.streak") + 1 : 1, forKey: "daily.streak")
        defaults.set(day, forKey: "daily.lastDay")
    }

    static func reset() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("daily.") {
            defaults.removeObject(forKey: key)
        }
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
        DailyChallenge.reset()
    }
}
