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

    private var microphone: XCUIElement { app.switches["Microphone"].firstMatch }
    private func isOn(_ on: Bool, within seconds: TimeInterval = 8) -> Bool {
        // XCTest's own waiting looks once a second, too slow for a session that lasts two.
        let end = Date().addingTimeInterval(seconds)
        repeat {
            if microphone.exists, microphone.value as? String == (on ? "1" : "0") { return true }
            usleep(100_000)
        } while Date() < end
        return false
    }
    private func toggleMicrophone() { microphone.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
    private func goHome() {
        for _ in 0..<3 where !microphone.waitForExistence(timeout: 1) { app.navigationBars.buttons.firstMatch.tap() }
    }
    private func openPage(_ name: String) {
        goHome()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 3), "no page: \(name)")
    }

    func testDictation() throws {
        continueAfterFailure = false
        app.launchEnvironment["TINYVOICE_TEST_WAV"] = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"]
        app.launch()
        XCTAssertTrue(app.staticTexts["TinyVoice"].waitForExistence(timeout: 5))
        snap("home")
        openPage("Words dictated")
        let reset = app.buttons["Reset word counts"].firstMatch
        if reset.isEnabled { reset.tap() }
        openPage("Keyboard setup")
        snap("setup")
        enableKeyboard()
        app.activate()

        openPage("Try the keyboard")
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
        app.buttons["বাংলা"].firstMatch.tap()  // the keyboard remembers the last language
        open.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 2) { allow.tap() }  // microphone, on first use
        snap("after-open")
        XCTAssertFalse(app.buttons["Stay in TinyVoice"].exists, "nothing to go back to: the tap came from this app")

        let start = app.buttons["Start dictation"].firstMatch
        if !start.waitForExistence(timeout: 5) { draft.tap() }
        XCTAssertTrue(start.waitForExistence(timeout: 5), "mic tap did not start the session")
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

        func tap(_ keys: String...) { for k in keys { app.buttons[k].firstMatch.tap() } }
        func typed() -> String { String((draft.value as? String ?? "").dropFirst(edited.count)) }
        tap("Space", "কখগ")
        XCTAssertTrue(app.buttons["ক"].firstMatch.waitForExistence(timeout: 3))
        snap("letters")
        tap("ক", "ি")
        XCTAssertEqual(typed(), " কি")
        tap("Voice", "ে")
        XCTAssertEqual(typed(), " কে", "a new vowel sign should replace the old one")
        tap("Delete")
        print("AFTER-DELETE", typed().unicodeScalars.map { String($0.value, radix: 16) })
        tap("Delete", "কখগ", "Shift")
        snap("shifted")
        tap("খ", "া", "ম")  // shift ends after one letter
        XCTAssertEqual(typed(), " খাম")
        app.buttons["জ"].firstMatch.press(forDuration: 0.7)
        XCTAssertEqual(typed(), " খাম০", "long press types the digit only")
        tap("১২৩")
        snap("symbols")
        tap("৫", "৳", "কখগ", "ক", "্য")
        XCTAssertEqual(typed(), " খাম০৫৳ক্য")
        for key in ["ব", "র", "ক", "ত", "ন", "ব", "র", "ক", "ত", "ন"] { tap(key) }
        XCTAssertEqual(typed(), " খাম০৫৳ক্যবরকতনবরকতন", "no lost or doubled taps")
        tap("Voice", "English")
        snap("english")
        let bangla = draft.value as? String ?? ""
        func english() -> String { String((draft.value as? String ?? "").dropFirst(bangla.count)) }
        tap("ABC")
        XCTAssertTrue(app.buttons["q"].firstMatch.waitForExistence(timeout: 3), "no capital in the middle of a sentence")
        snap("abc")
        tap("Space", "h", "i", ".", "Space", "T", "o")
        XCTAssertEqual(english(), " hi. To", "capital after a full stop")
        app.buttons["p"].firstMatch.press(forDuration: 0.7)
        app.buttons["Shift"].firstMatch.doubleTap()
        tap("O", "K", "Shift", "a", "123")
        snap("123")
        tap("5", "ABC", "b")
        XCTAssertEqual(english(), " hi. To0OKa5b")
        tap("Voice")

        app.buttons["Voice"].firstMatch.exists ? app.buttons["Voice"].firstMatch.tap() : ()
        app.descendants(matching: .any)["TinyVoice settings"].firstMatch.tap()
        XCTAssertTrue(microphone.waitForExistence(timeout: 5), "the cog should leave the open page")
        snap("home-after")
        XCTAssertFalse(app.staticTexts["Set up the keyboard"].exists, "setup is done")
        openPage("Words dictated")
        let count = app.descendants(matching: .any)["বাংলা words"].firstMatch
        let spoken = text.split(separator: " ").count
        XCTAssertEqual(count.value as? String, "\(spoken)", "typed words must not count")
        snap("words")
        reset.tap()
        XCTAssertEqual(count.value as? String, "0")

        openPage("Privacy and stored data")
        let texts = app.descendants(matching: .any)["Dictated texts"].firstMatch
        let clear = app.buttons["Clear stored data"].firstMatch
        XCTAssertEqual(texts.value as? String, "1")
        XCTAssertEqual(app.descendants(matching: .any)["Voice recordings"].firstMatch.value as? String, "0")
        snap("stored")
        clear.tap()
        XCTAssertEqual(texts.value as? String, "0")
        goHome()
        app.buttons["About and credits"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Credits"].waitForExistence(timeout: 3))
        sleep(1)
        snap("about")
        XCTAssertTrue(app.descendants(matching: .any)["apps@tareq.co"].firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["Terms of Use"].firstMatch.exists)
        let license = app.buttons["Apache License 2.0 (tinyasr)"].firstMatch
        for _ in 0..<3 where !(license.exists && license.isHittable) { app.swipeUp() }
        license.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Apache License'")).firstMatch.waitForExistence(timeout: 3))
    }

    /// Runs after testDictation, which turns the keyboard on.
    func testOpenedFromAnotherApp() throws {
        continueAfterFailure = false
        app.launchEnvironment["TINYVOICE_TEST_WAV"] = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"]
        app.launch()
        settings.launch()
        let search = settings.searchFields.firstMatch
        for _ in 0..<3 where !search.isHittable { settings.swipeDown() }
        search.tap()
        let open = settings.descendants(matching: .any)["Open TinyVoice to start"].firstMatch
        for _ in 0..<4 where !open.waitForExistence(timeout: 2) { settings.buttons["Next keyboard"].firstMatch.tap() }
        open.tap()
        XCTAssertTrue(app.staticTexts["Microphone is ready"].waitForExistence(timeout: 8))
        for step in 1...6 { snap("way-back-\(step)") }  // moments of the animation
        let back = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["breadcrumb"].firstMatch
        if back.waitForExistence(timeout: 3) { back.tap() } else { print("NOTE no breadcrumb"); settings.activate() }
        let start = settings.buttons["Start dictation"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 8), "session is not running in the other app")
        snap("back-in-other-app")
        app.activate()
        XCTAssertTrue(isOn(true))
        XCTAssertFalse(app.buttons["Stay in TinyVoice"].exists, "opened by hand: show the main page")
        settings.activate()
        let cog = settings.descendants(matching: .any)["TinyVoice settings"].firstMatch
        XCTAssertTrue(cog.waitForExistence(timeout: 8))
        snap("cog")
        cog.tap()
        XCTAssertTrue(microphone.waitForExistence(timeout: 8), "the cog did not open the app")
        XCTAssertFalse(app.buttons["Stay in TinyVoice"].exists, "the user wanted to come here")
        app.terminate()
        settings.activate()
        XCTAssertTrue(cog.waitForExistence(timeout: 8))
        cog.tap()
        XCTAssertTrue(isOn(false), "the cog must not turn on the microphone")
        app.terminate()
        settings.activate()
        XCTAssertTrue(open.waitForExistence(timeout: 10), "a closed app should count as off")
        open.tap()
        XCTAssertTrue(app.buttons["Stay in TinyVoice"].waitForExistence(timeout: 8), "not shown when the app was closed")
        app.buttons["Stay in TinyVoice"].tap()
        XCTAssertTrue(isOn(true))
        toggleMicrophone()
        XCTAssertTrue(isOn(false))
    }

    /// Runs after testDictation, which turns the keyboard on. The keyboard used to crash
    /// when it appeared again; iOS then shows its own keyboard instead.
    func testKeyboardAppearsAgain() throws {
        continueAfterFailure = false
        app.launch()
        openPage("Try the keyboard")
        let draft = app.descendants(matching: .any)["draft"].firstMatch
        let cog = app.descendants(matching: .any)["TinyVoice settings"].firstMatch
        for _ in 0..<4 where !cog.waitForExistence(timeout: 2) { app.buttons["Next keyboard"].firstMatch.tap() }
        for round in 1...12 {
            if round % 3 == 0 {
                XCUIDevice.shared.press(.home)
                app.activate()
            } else {  // a new page with a new text field
                openPage("Try the keyboard")
            }
            if !cog.waitForExistence(timeout: 3) { draft.tap() }
            XCTAssertTrue(cog.waitForExistence(timeout: 3), "round \(round)")
        }
    }

    /// Runs after testDictation, which turns the keyboard on.
    func testReplacement() throws {
        continueAfterFailure = false
        app.launchEnvironment["TINYVOICE_TEST_WAV"] = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"]
        app.launch()
        toggleMicrophone()
        XCTAssertTrue(isOn(true))
        openPage("Text replacements")
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS 'replaced with'"))
        func deleteAll() {
            while rows.firstMatch.waitForExistence(timeout: 1) {
                rows.firstMatch.swipeLeft()
                app.buttons["Delete"].firstMatch.tap()
                sleep(1)
            }
        }
        deleteAll()
        func add(_ find: String, _ replace: String) {
            app.buttons["Add replacement"].tap()
            XCTAssertFalse(app.buttons["Save"].isEnabled)
            app.textFields["find"].tap()
            app.textFields["find"].typeText(find)
            app.textFields["replace"].tap()
            app.textFields["replace"].typeText(replace)
            snap("editor")
            app.buttons["Save"].tap()
            XCTAssertTrue(app.buttons["Add replacement"].waitForExistence(timeout: 3))
        }
        add("হ্যাজেল্ট", "ভুল")
        add("হ্যাজেল্ট।", "হেজেলনাট")  // the same words: updates the first
        add("কাপ ভরা", "কাপভর্তি")
        snap("replacements")
        XCTAssertEqual(rows.count, 2)

        openPage("Try the keyboard")
        let draft = app.descendants(matching: .any)["draft"].firstMatch
        draft.tap()
        let start = app.buttons["Start dictation"].firstMatch
        for _ in 0..<4 where !start.waitForExistence(timeout: 2) { app.buttons["Next keyboard"].firstMatch.tap() }
        app.buttons["বাংলা"].firstMatch.tap()
        start.tap()
        XCTAssertTrue(app.buttons["Stop dictation"].waitForExistence(timeout: 5))
        app.buttons["Stop dictation"].tap()
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        sleep(1)
        let text = draft.value as? String ?? ""
        print("TYPED", text)
        XCTAssertTrue(text.contains("বাদাম হেজেলনাট এবং"), text)
        XCTAssertTrue(text.contains("একটি কাপভর্তি কফির"), text)
        XCTAssertFalse(text.contains("হ্যাজেল্ট"), text)

        app.terminate()
        app.launch()
        openPage("Text replacements")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 3), "not kept after a restart")
        deleteAll()
        XCTAssertEqual(rows.count, 0)
    }

    func testIdleTimeTurnsOffMicrophone() throws {
        app.launchEnvironment["TINYVOICE_TEST_WAV"] = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"]
        app.launchArguments = ["-idleMinutes", "0"]
        app.launch()
        toggleMicrophone()
        XCTAssertTrue(isOn(true))
        XCTAssertTrue(isOn(false), "session did not end")

        app.launchArguments = []
        app.launch()
        toggleMicrophone()
        XCTAssertTrue(isOn(true))
        XCTAssertFalse(isOn(false, within: 6), "default must be longer")
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Turn off after'")).firstMatch
        picker.tap()
        app.buttons["1 hour"].firstMatch.tap()
        app.launch()
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue("\(picker.label) \(picker.value ?? "")".contains("1 hour"), "not kept: \(picker.label)")
        snap("idle")
        picker.tap()
        app.buttons["10 minutes"].firstMatch.tap()
    }

    private func enableKeyboard() {
        settings.terminate()  // it may still show an old page
        let setup = app.buttons["Open Settings"].firstMatch
        for _ in 0..<3 where !(setup.exists && setup.isHittable) { app.swipeUp() }
        setup.tap()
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
