import XCTest

/// M1 "Hear it": the reminder card plays the song within a second; the end card says the step is done.
final class HearItUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTappingTheReminderPlaysTheSongWithinASecond() {
        let app = XCUIApplication()
        app.launchArguments += ["-StepbopReset", "YES", "-StepbopScreen", "landing"]
        app.launch()

        let card = app.buttons["landing.reminderCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["landing.setup"].exists)
        card.tap()

        let playPause = app.buttons["player.playPause"]
        XCTAssertTrue(playPause.waitForExistence(timeout: 1.0), "player did not appear within a second")
        XCTAssertEqual(playPause.label, "Pause", "song is not playing")

        playPause.tap()
        XCTAssertEqual(playPause.label, "Play")
        playPause.tap()
        XCTAssertEqual(playPause.label, "Pause")

        app.buttons["player.close"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 2))
    }

    func testWhenTheSongEndsTheStepIsDone() {
        let app = XCUIApplication()
        app.launchArguments += ["-StepbopReset", "YES", "-StepbopScreen", "player", "-StepbopSeek", "82"]
        app.launch()

        let endCard = app.staticTexts["player.endCard"]
        XCTAssertTrue(endCard.waitForExistence(timeout: 10))
        XCTAssertEqual(endCard.label, "The song ends. The step is done.")
        XCTAssertTrue(app.buttons["Set up a routine"].exists)
    }

    func testColdLaunchShowsTheLandingWithoutAnyForm() {
        let app = XCUIApplication()
        app.launchArguments += ["-StepbopReset", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["landing.reminderCard"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.textFields.count, 0)
        XCTAssertEqual(app.secureTextFields.count, 0)
    }
}
