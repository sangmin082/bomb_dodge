import Foundation

/// 기록 — UserDefaults에 저장
enum Records {
    private static var defaults: UserDefaults { .standard }

    /// 한 판에서 가장 많이 통과한 단계 수
    static var best: Int { defaults.integer(forKey: "record.best") }
    static var plays: Int { defaults.integer(forKey: "record.plays") }

    /// 한 판을 기록한다. 최고 기록을 넘었으면 true.
    @discardableResult
    static func add(cleared: Int) -> Bool {
        defaults.set(plays + 1, forKey: "record.plays")
        guard cleared > best else { return false }
        defaults.set(cleared, forKey: "record.best")
        return true
    }
}

/// UI 테스트용 실행 인자: `-uiTestSeed <n>`(판 고정), `-uiTestAutoPilot YES`(자동으로 피함)
enum LaunchOptions {
    static var seed: UInt64? {
        let value = UserDefaults.standard.integer(forKey: "uiTestSeed")
        return value > 0 ? UInt64(value) : nil
    }
    static var autoPilot: Bool { UserDefaults.standard.bool(forKey: "uiTestAutoPilot") }
}
