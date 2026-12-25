import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
///
/// `-uiTestSeed <n>`으로 판을 고정하고, `-uiTestAutoPilot YES`면 주인공이 스스로 피한다.
final class PlaythroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: - 도우미

    private func launch(language: String = "ko", autoPilot: Bool) {
        let locale = language == "ko" ? "ko_KR" : "en_US"
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                               "-uiTestSeed", "7", "-uiTestAutoPilot", autoPilot ? "YES" : "NO"]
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

    private func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "없음: \(identifier)", file: file, line: line)
        target.tap()
    }

    /// level 표시가 text가 될 때까지 기다린다.
    private func waitForLevel(_ text: String, timeout: TimeInterval, file: StaticString = #filePath, line: UInt = #line) {
        let level = element("level")
        let start = Date()
        while Date().timeIntervalSince(start) < timeout {
            if level.exists, level.label == text { return }
            usleep(200_000)
        }
        XCTFail("단계 표시가 '\(text)'가 되지 않았습니다 (지금: \(level.exists ? level.label : "없음"))", file: file, line: line)
    }

    // MARK: - 테스트

    /// 첫 화면 → 규칙 → 게임(자동 조종으로 단계가 오름) → 일시정지 → 계속 → 그만하기
    func testHomeRulesAndPlay() {
        launch(autoPilot: true)
        XCTAssertTrue(app.staticTexts["폭탄 피하기"].waitForExistence(timeout: 10))
        sleep(3) // 시범 플레이에 경고가 뜬 모습
        shot("01-home")

        tap("rules")
        XCTAssertTrue(app.staticTexts["패턴"].waitForExistence(timeout: 5))
        shot("02-rules")
        app.buttons["닫기"].tap()

        tap("play")
        waitForLevel("단계 1", timeout: 5)
        sleep(2)
        shot("03-level1")

        // 자동 조종이 한 번도 맞지 않고 단계를 올린다.
        waitForLevel("단계 4", timeout: 40)
        XCTAssertEqual(element("lives").label, "목숨 3")
        sleep(1)
        shot("04-level4")

        tap("pause")
        XCTAssertTrue(app.staticTexts["일시정지"].waitForExistence(timeout: 3))
        shot("05-paused")
        // 멈춘 동안에는 단계가 오르지 않는다.
        let frozen = element("level").label
        sleep(4)
        XCTAssertEqual(element("level").label, frozen)

        tap("resume")
        waitForLevel("단계 6", timeout: 40)
        shot("06-level6")

        tap("pause")
        app.buttons["그만하기"].tap()
        XCTAssertTrue(element("play").waitForExistence(timeout: 5))
    }

    /// 가만히 서 있으면 맞아서 게임이 끝나고, 기록이 남고, 다시 할 수 있다.
    func testStandingStillLosesThenRetry() {
        launch(autoPilot: false)
        tap("play")
        let retry = element("retry")
        XCTAssertTrue(retry.waitForExistence(timeout: 120), "가만히 있는데 게임이 끝나지 않았습니다")
        shot("07-game-over")
        XCTAssertEqual(element("lives").label, "목숨 0")

        retry.tap()
        waitForLevel("단계 1", timeout: 5)
        XCTAssertEqual(element("lives").label, "목숨 3")

        // 끌어서 움직이면 조이스틱이 보인다.
        let screen = app.windows.firstMatch
        let from = screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        let to = screen.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.75))
        from.press(forDuration: 0.3, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.5)
        shot("08-moved")
    }

    /// 영어 화면
    func testEnglish() {
        launch(language: "en", autoPilot: true)
        XCTAssertTrue(app.staticTexts["Bomb Dodge"].waitForExistence(timeout: 10))
        sleep(2)
        shot("09-home-en")
        tap("play")
        waitForLevel("Level 2", timeout: 30)
        sleep(1)
        shot("10-play-en")
    }
}
