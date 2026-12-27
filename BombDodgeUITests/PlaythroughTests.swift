import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
///
/// `-uiTestAutoPilot YES`면 주인공이 스스로 골인 지점까지 가고, `-stage.stars.<n> <별>`로 깬 기록을 미리 넣는다.
final class PlaythroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: - 도우미

    private func launch(language: String = "ko", autoPilot: Bool, cleared: [Int: Int] = [:], freeRevive: Bool = false) {
        let locale = language == "ko" ? "ko_KR" : "en_US"
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                               "-uiTestAutoPilot", autoPilot ? "YES" : "NO", "-uiTestReset", "YES",
                               "-uiTestDailyNumber", "20261226"]
        if freeRevive { app.launchArguments += ["-uiTestFreeRevive", "YES"] }
        for (stage, stars) in cleared {
            app.launchArguments += ["-stage.stars.\(stage)", "\(stars)"]
        }
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func tap(_ identifier: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "없음: \(identifier)", file: file, line: line)
        target.tap()
    }

    /// 판의 (x, y) 지점을 누른다 (0~1 비율).
    private func tapBoard(_ x: CGFloat, _ y: CGFloat) {
        element("board").coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    }

    /// 주인공의 바로 앞 칸을 세 번 누른다 (출발 통로에서라면 첫 방의 둘째 줄까지 간다).
    private func stepIntoBombs() {
        for _ in 0..<3 {
            tapBoard(0.42, 0.5)
            usleep(400_000)
        }
    }

    // MARK: - 테스트

    /// 지도 → 규칙 → 1스테이지를 자동 조종으로 깸(별 3개) → 다음 스테이지 → 일시정지 → 지도(기록 반영)
    func testMapRulesAndClear() {
        launch(autoPilot: true)
        XCTAssertTrue(app.staticTexts["폭탄 피하기"].waitForExistence(timeout: 10))
        XCTAssertEqual(element("total-stars").label, "별 0")
        XCTAssertFalse(element("node-2").isEnabled, "2스테이지는 잠겨 있어야 한다")
        shot("01-map-first")

        tap("rules")
        XCTAssertTrue(app.staticTexts["움직이기"].waitForExistence(timeout: 5))
        shot("02-rules")
        app.buttons["닫기"].tap()

        tap("play")
        XCTAssertTrue(element("stage").waitForExistence(timeout: 5))
        XCTAssertEqual(element("stage").label, "스테이지 1")

        XCTAssertTrue(element("cleared-title").waitForExistence(timeout: 40), "자동 조종이 1스테이지를 깨지 못했습니다")
        XCTAssertEqual(element("earned-stars").label, "별 3")
        sleep(1)
        shot("03-cleared")

        // 자동 조종이 2스테이지도 금방 깨므로, 넘어가자마자 멈춘다.
        tap("next")
        tap("pause")
        XCTAssertTrue(app.staticTexts["일시정지"].waitForExistence(timeout: 3))
        XCTAssertEqual(element("stage").label, "스테이지 2")
        shot("04-paused")
        tap("to-map")

        XCTAssertTrue(element("play").waitForExistence(timeout: 5))
        XCTAssertEqual(element("total-stars").label, "별 3")
        XCTAssertTrue(element("node-2").isEnabled)
        XCTAssertFalse(element("node-3").isEnabled)
    }

    /// 폭발 구간에 서 있기만 하면 세 번 맞고 실패한다. 다시 하면 목숨이 돌아온다.
    func testStandingInBombsFails() {
        launch(autoPilot: false, freeRevive: true)
        tap("play")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        sleep(1)
        shot("06-stage1-start")

        let retry = element("retry")
        var taps = 0
        while !retry.exists, taps < 40 {
            // 화면은 주인공을 따라간다. 바로 앞 칸을 세 번 눌러 첫 방 안으로 들어가 기다린다
            // (맞으면 통로로 돌아오므로 다시 들어간다).
            stepIntoBombs()
            if taps == 0 { shot("07-walking") }
            sleep(4)
            taps += 1
        }
        XCTAssertTrue(retry.exists, "폭발 구간에 서 있는데 실패하지 않았습니다")
        XCTAssertEqual(element("lives").label, "목숨 0")
        shot("08-failed")

        // 이어하기: 목숨 하나로 돌아오고, 다시 실패하면 이어하기는 더 없다.
        tap("revive")
        sleep(1)
        XCTAssertEqual(element("lives").label, "목숨 1")
        taps = 0
        while !retry.exists, taps < 20 {
            stepIntoBombs()
            sleep(4)
            taps += 1
        }
        XCTAssertTrue(retry.exists, "이어한 뒤 다시 실패하지 않았습니다")
        XCTAssertFalse(element("revive").exists, "이어하기는 한 판에 한 번")

        retry.tap()
        sleep(1)
        XCTAssertEqual(element("lives").label, "목숨 3")
    }

    /// 여러 세계를 깬 지도와 뒤쪽 스테이지의 모습
    func testLaterWorlds() {
        var cleared: [Int: Int] = [:]
        for stage in 1...33 { cleared[stage] = stage % 4 == 0 ? 2 : 3 }
        launch(autoPilot: true, cleared: cleared)
        XCTAssertTrue(element("play").waitForExistence(timeout: 10))
        sleep(2)
        shot("09-map-world4")

        tap("play")
        XCTAssertEqual(element("stage").label, "스테이지 34")
        sleep(6)
        shot("10-stage34")
        XCTAssertTrue(element("cleared-title").waitForExistence(timeout: 90), "자동 조종이 34스테이지를 깨지 못했습니다")
        XCTAssertEqual(element("earned-stars").label, "별 3")
    }

    /// 오늘의 피하기: 자동 조종으로 깨면 기록과 연속 일수가 남는다.
    func testDailyDodge() {
        launch(autoPilot: true)
        XCTAssertTrue(element("daily").waitForExistence(timeout: 10))
        XCTAssertEqual(element("daily").label, "오늘의 피하기, 별 0")
        tap("daily")
        XCTAssertTrue(element("stage").waitForExistence(timeout: 5))
        XCTAssertEqual(element("stage").label, "오늘의 피하기")
        sleep(5)
        shot("14-daily")
        XCTAssertTrue(element("cleared-title").waitForExistence(timeout: 120), "자동 조종이 오늘의 피하기를 깨지 못했습니다")
        XCTAssertEqual(element("streak").label, "연속 1일")
        XCTAssertFalse(element("next").exists)
        sleep(1)
        shot("15-daily-cleared")
        app.buttons["지도로"].tap()
        XCTAssertTrue(element("play").waitForExistence(timeout: 5))
        XCTAssertEqual(element("daily").label, "오늘의 피하기, 별 3")
        shot("16-map-daily-done")
    }

    /// 영어 화면
    func testEnglish() {
        launch(language: "en", autoPilot: true, cleared: [1: 3, 2: 2, 3: 3, 4: 3, 5: 1, 6: 3, 7: 3, 8: 3, 9: 3, 10: 3, 11: 3])
        XCTAssertTrue(app.staticTexts["Bomb Dodge"].waitForExistence(timeout: 10))
        sleep(2)
        shot("11-map-en")
        tap("play")
        XCTAssertEqual(element("stage").label, "Stage 12")
        sleep(4)
        shot("12-stage12-en")
        XCTAssertTrue(element("cleared-title").waitForExistence(timeout: 60))
        sleep(1)
        shot("13-cleared-en")
    }
}
