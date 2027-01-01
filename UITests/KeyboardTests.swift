import XCTest

/// Needs TEST_RUNNER_TINYVOICE_TEST_WAV: a 16 kHz mono Bangla clip.
final class KeyboardTests: XCTestCase {
    let app = XCUIApplication()
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")

    func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testDictation() throws {
        continueAfterFailure = false
        app.launchEnvironment["TINYVOICE_TEST_WAV"] = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"]
        app.launch()
        enableKeyboard()
        app.activate()

        let draft = app.descendants(matching: .any)["draft"].firstMatch
        // A tap during the switch back from Settings can get lost.
        for _ in 0..<3 where !app.keyboards.firstMatch.exists {
            draft.tap()
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 3)
        }
        let open = app.descendants(matching: .any)["Open TinyVoice to start"].firstMatch
        for _ in 0..<4 where !open.waitForExistence(timeout: 2) {
            let globe = app.buttons["Next keyboard"].firstMatch
            guard globe.exists else { break }
            globe.tap()
        }
        snap("keyboard")
        if !open.exists { print("TREE", app.debugDescription) }
        XCTAssertTrue(open.exists, "voice keyboard did not appear")
        open.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
        if allow.waitForExistence(timeout: 2) { print("NOTE system asked before opening the app"); allow.tap() }
        snap("after-open")
        XCTAssertTrue(app.buttons["Stop listening session"].waitForExistence(timeout: 8), "mic tap did not start the session")

        let start = app.buttons["Start dictation"].firstMatch
        if !start.waitForExistence(timeout: 3) { draft.tap() }
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let stop = app.buttons["Stop dictation"].firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "keyboard did not show listening")
        snap("listening")
        stop.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        sleep(1)
        snap("typed")
        let text = draft.value as? String ?? ""
        print("TYPED", text)
        XCTAssertTrue(text.contains("জার্মানির"), "got: \(text)")

        XCTAssertTrue(text.hasSuffix("।"))
        app.buttons[","].firstMatch.tap()
        app.buttons["Space"].firstMatch.tap()
        app.buttons["?"].firstMatch.tap()
        let edited = draft.value as? String ?? ""
        XCTAssertEqual(edited, String(text.dropLast()) + "?", "marks should replace each other")
    }

    private func enableKeyboard() {
        app.buttons["Open Settings"].tap()
        let keyboards = settings.descendants(matching: .any).matching(NSPredicate(format: "label == 'Keyboards'")).firstMatch
        if !keyboards.waitForExistence(timeout: 4) {
            print("NOTE settings did not open on TinyVoice; retrying")
            app.activate()
            app.buttons["Open Settings"].tap()
        }
        if !keyboards.waitForExistence(timeout: 4) {
            print("NOTE going through Settings > Apps")
            let apps = settings.buttons["com.apple.settings.apps"].firstMatch
            for _ in 0..<6 where !apps.isHittable { settings.swipeUp() }
            apps.tap()
            let row = settings.buttons["TinyVoice"].firstMatch
            for _ in 0..<6 where !(row.exists && row.isHittable) { settings.swipeUp() }
            row.tap()
        }
        snap("app settings")
        XCTAssertTrue(keyboards.waitForExistence(timeout: 5), "no Keyboards row")
        keyboards.tap()
        for name in ["TinyVoice", "Allow Full Access"] {
            let toggle = settings.switches[name].firstMatch
            XCTAssertTrue(toggle.waitForExistence(timeout: 5), "missing switch: \(name)")
            if toggle.value as? String != "1" {
                toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
                let allow = settings.alerts.buttons["Allow"]
                if allow.waitForExistence(timeout: 2) { allow.tap() }
            }
        }
        snap("settings")
    }
}
