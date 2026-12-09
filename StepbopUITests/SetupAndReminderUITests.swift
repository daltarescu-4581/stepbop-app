import XCTest

/// Writes a full-screen screenshot to `$STEPBOP_SHOTS/<name>.png` when the runner has that variable
/// (scripts/ui-shots.sh sets it), and always attaches it to the test result.
func shot(_ name: String, _ test: XCTestCase, screen: XCUIScreenshot = XCUIScreen.main.screenshot()) {
    let attachment = XCTAttachment(screenshot: screen)
    attachment.name = name
    attachment.lifetime = .keepAlways
    test.add(attachment)
    if let dir = ProcessInfo.processInfo.environment["STEPBOP_SHOTS"], !dir.isEmpty {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? screen.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}

/// M2 consent and one-screen setup; M3 the evening and the real 10-second reminder.
final class SetupAndReminderUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testConsentThenOneScreenSetupThenEvening() {
        let app = XCUIApplication()
        app.launchArguments += ["-StepbopReset", "YES", "-StepbopScreen", "landing"]
        app.launch()

        app.buttons["landing.setup"].tap()
        let agree = app.buttons["consent.agree"]
        XCTAssertTrue(agree.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["A parent says yes first."].exists)
        XCTAssertTrue(app.staticTexts["consent.hint"].exists)
        XCTAssertFalse(agree.isEnabled, "I agree stays off until both boxes are ticked")
        app.buttons["consent.adult"].tap()
        XCTAssertFalse(agree.isEnabled)
        app.buttons["consent.guardian"].tap()
        XCTAssertTrue(agree.isEnabled)
        agree.tap()

        let name = app.textFields["setup.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        XCTAssertEqual(app.textFields.count, 1, "setup is one name field")
        name.tap()
        name.typeText("Theo")
        let card = app.otherElements["setup.card"]
        XCTAssertTrue(card.label.contains("Time for Theo's bath, 6:30 PM"), card.label)
        XCTAssertTrue(app.staticTexts["setup.nameLine"].label.contains("sings Theo's name"))
        app.buttons["setup.continue"].tap()

        XCTAssertTrue(app.staticTexts["Theo's evening"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["evening.try"].exists)
        XCTAssertTrue(app.staticTexts["On the iPhone app, this reminder can arrive even if Stepbop is closed."].exists)
    }

    /// The reminder is scheduled with the right words and link, and tapping it plays the song. CI-safe: a stub
    /// notification center (`-uiTestNotificationsAuthorized YES`) reports `.authorized`, records the request, and
    /// opens the request's deep link once its interval passes. Hosted CI simulators never answer the real system
    /// permission request, so the real thing is checked locally by `testRealNotificationArrivesAndTappingItPlaysTheSong`.
    func testTenSecondReminderArrivesAndTappingItPlaysTheSong() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-StepbopReset", "YES", "-StepbopFamily", "Theo", "-StepbopScreen", "evening",
                                "-StepbopClock", "18:24", "-StepbopTrySeconds", "4",
                                "-uiTestNotificationsAuthorized", "YES"]
        app.launch()

        let tryButton = app.buttons["evening.try"]
        XCTAssertTrue(tryButton.waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["evening.scheduled"].exists)
        tryButton.tap()

        let scheduled = app.staticTexts["evening.scheduled"]
        XCTAssertTrue(scheduled.waitForExistence(timeout: 10), "the reminder was not scheduled")
        let recorded = ((scheduled.value as? String) ?? "").split(separator: ";").map(String.init)
        let tries = recorded.filter { $0.hasPrefix("try.") }
        XCTAssertEqual(tries.count, 1, "exactly one try reminder is scheduled: \(recorded)")
        XCTAssertTrue(tries.first?.hasSuffix("|Time for Theo's bath|delay=4") == true, "title and delay: \(tries)")

        // The stub "delivers and taps" the reminder: the same deep link a real tap opens.
        let playPause = app.buttons["player.playPause"]
        XCTAssertTrue(playPause.waitForExistence(timeout: 15), "tapping the reminder did not open the player")
        XCTAssertEqual(playPause.label, "Pause", "the song is playing")
    }

    /// Local only: a real local notification, tapped from outside the app, plays the song. Needs the real system
    /// notification center, so it runs only when `STEPBOP_REAL_NOTIFICATIONS=1` (`scripts/test.sh` sets it).
    func testRealNotificationArrivesAndTappingItPlaysTheSong() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STEPBOP_REAL_NOTIFICATIONS"] == "1",
                          "real notification delivery runs locally via scripts/test.sh")
        let app = XCUIApplication()
        app.launchArguments += ["-StepbopReset", "YES", "-StepbopFamily", "Theo", "-StepbopScreen", "evening",
                                "-StepbopClock", "18:24", "-StepbopTrySeconds", "8"]
        app.launch()

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let tryButton = app.buttons["evening.try"]
        XCTAssertTrue(tryButton.waitForExistence(timeout: 5))
        shot("evening", self)
        tryButton.tap()

        // First time only: the system asks. Allow.
        let allow = springboard.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 4) {
            shot("permission", self)
            allow.tap()
        }
        // A fresh simulator is slow to answer the first permission request, so wait generously.
        XCTAssertTrue(app.staticTexts["evening.scheduled"].waitForExistence(timeout: 15))

        // Leave the app, the way a parent would.
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "Time for Theo's bath")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 20), "the reminder never arrived")
        Thread.sleep(forTimeInterval: 0.6)
        shot("notification", self)
        banner.tap()

        let playPause = app.buttons["player.playPause"]
        XCTAssertTrue(playPause.waitForExistence(timeout: 6))
        XCTAssertEqual(playPause.label, "Pause", "the song is playing")
        Thread.sleep(forTimeInterval: 1.5)
        shot("song-after-tap", self)
    }
}
