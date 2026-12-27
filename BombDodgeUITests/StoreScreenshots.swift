import XCTest

/// App Store 제출용 스크린샷. store-screenshots 워크플로가 `TEST_RUNNER_STORE_LANG=ko|en`으로 돌린다.
/// (평소 UI 테스트에서는 건너뛴다.) 이름 앞의 숫자가 스토어에 보이는 순서다.
final class StoreScreenshots: XCTestCase {

    private var app: XCUIApplication!
    private var language: String { ProcessInfo.processInfo.environment["STORE_LANG"] ?? "" }

    override func setUpWithError() throws {
        try XCTSkipIf(language.isEmpty, "스토어 스크린샷은 store-screenshots 워크플로에서만 찍는다")
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// stage 앞까지 깬 기록으로 앱을 띄운다.
    private func launch(clearedBefore stage: Int) {
        let locale = language == "ko" ? "ko_KR" : "en_US"
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                               "-uiTestAutoPilot", "YES", "-uiTestReset", "YES", "-uiTestDailyNumber", "20261226"]
        if stage > 1 {
            for number in 1..<stage {
                app.launchArguments += ["-stage.stars.\(number)", number % 5 == 0 ? "2" : "3"]
            }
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

    private func tap(_ identifier: String) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 10), "없음: \(identifier)")
        target.tap()
    }

    /// stage를 시작하고 seconds초 뒤의 모습
    private func play(stage: Int, after seconds: UInt32, name: String) {
        launch(clearedBefore: stage)
        tap("play")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        sleep(seconds)
        shot(name)
    }

    /// 꺾이는 길과 벽이 있는 방 (사막)
    func test1_Desert() { play(stage: 12, after: 4, name: "1 사막") }

    /// 지도: 여러 세계를 깬 모습
    func test2_Map() {
        launch(clearedBefore: 24)
        XCTAssertTrue(element("play").waitForExistence(timeout: 10))
        sleep(2)
        shot("2 지도")
    }

    /// 겹친 패턴 (용암 동굴)
    func test3_Lava() { play(stage: 34, after: 6, name: "3 용암") }

    /// 오늘의 피하기
    func test4_Daily() {
        launch(clearedBefore: 8)
        tap("daily")
        XCTAssertTrue(element("board").waitForExistence(timeout: 5))
        sleep(5)
        shot("4 오늘의 피하기")
    }

    /// 눈밭
    func test5_Snow() { play(stage: 23, after: 5, name: "5 눈밭") }

    /// 별 세 개로 깬 화면
    func test6_Cleared() {
        launch(clearedBefore: 3)
        tap("play")
        XCTAssertTrue(element("cleared-title").waitForExistence(timeout: 90))
        sleep(2)
        shot("6 성공")
    }
}
