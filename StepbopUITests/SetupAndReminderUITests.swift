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

    /// A real local notification, tapped from outside the app, plays the song.
    func testTenSecondReminderArrivesAndTappingItPlaysTheSong() throws {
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
        XCTAssertTrue(app.staticTexts["evening.scheduled"].waitForExistence(timeout: 4))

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
