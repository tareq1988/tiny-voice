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
        app.buttons["Start listening session"].tap()
        let draft = app.descendants(matching: .any)["draft"].firstMatch
        draft.tap()
        let mic = app.buttons["Start dictation"].firstMatch
        for _ in 0..<4 where !mic.waitForExistence(timeout: 2) { app.buttons["Next keyboard"].firstMatch.tap() }

        app.buttons["বাংলা"].firstMatch.tap()
        // Typing scrolls the page a little: bring the logo back.
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 90)))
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
        for _ in 0..<2 { app.swipeUp() }
        snap("5-storage")
    }
}
