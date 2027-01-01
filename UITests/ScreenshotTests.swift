import XCTest

/// App Store screenshots. Run after KeyboardTests, which turns the keyboard on.
final class ScreenshotTests: XCTestCase {
    func testScreenshots() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        func snap(_ name: String) {
            sleep(1)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        app.launchEnvironment["TINYVOICE_TEST_WAV"] = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"]
        app.launch()
        app.switches["Microphone"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        app.buttons["Try the keyboard"].firstMatch.tap()
        let draft = app.descendants(matching: .any)["draft"].firstMatch
        draft.tap()
        let mic = app.buttons["Start dictation"].firstMatch
        for _ in 0..<4 where !mic.waitForExistence(timeout: 2) { app.buttons["Next keyboard"].firstMatch.tap() }

        app.buttons["বাংলা"].firstMatch.tap()
        mic.tap()
        XCTAssertTrue(app.buttons["Stop dictation"].waitForExistence(timeout: 5))
        snap("1-listening")
        app.buttons["Stop dictation"].tap()
        XCTAssertTrue(app.buttons["কখগ"].waitForExistence(timeout: 10))
        snap("2-bangla")
        app.buttons["কখগ"].tap()
        snap("3-bangla-letters")
        app.buttons["Voice"].tap()
        app.buttons["English"].firstMatch.tap()
        app.buttons["ABC"].tap()
        snap("4-english-letters")
        app.terminate()
        app.launch()
        snap("5-home")
    }
}
