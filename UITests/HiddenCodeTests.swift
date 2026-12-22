import XCTest

final class HiddenCodeTests: XCTestCase {
    /// Makes a hidden passcode the way a person would, leaving the app while it is read out.
    @MainActor
    func testMakingAHiddenPasscode() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssert(app.buttons["Hidden passcode"].waitForExistence(timeout: 30))
        shoot("1-start")
        app.buttons["Hidden passcode"].tap()
        XCTAssert(app.buttons["Make a hidden passcode"].waitForExistence(timeout: 10))
        shoot("2-home")
        app.buttons["Make a hidden passcode"].tap()
        XCTAssert(app.buttons["Next"].waitForExistence(timeout: 10))
        shoot("3-length")
        app.buttons["Next"].tap()
        XCTAssert(app.buttons["Copy backup"].waitForExistence(timeout: 60))
        XCTAssertFalse(app.buttons["I've emailed it, next"].isEnabled)
        app.buttons["Copy backup"].tap()
        shoot("4-backup")
        app.buttons["I've emailed it, next"].tap()
        XCTAssert(app.buttons["Start"].waitForExistence(timeout: 10))
        shoot("5-read")
        app.buttons["Start"].tap()
        let reading = app.staticTexts["Reading now. Go to Settings."]
        XCTAssert(reading.waitForExistence(timeout: 120))
        shoot("6-reading")

        // The reading must carry on, and finish, while another app is open.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 45)
        app.activate()
        XCTAssert(reading.exists, "stopped early")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 75)
        app.activate()
        XCTAssert(reading.waitForNonExistence(timeout: 5), "still reading, so it was held up in the background")

        app.buttons["My iPhone accepted it"].tap()
        shoot("7-done")
        app.buttons["Finish"].tap()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Locked until'")).firstMatch.waitForExistence(timeout: 5))
        shoot("8-locked")
    }

    @MainActor
    private func shoot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
