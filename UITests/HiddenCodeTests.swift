import XCTest

final class HiddenCodeTests: XCTestCase {
    /// The main screen, typical prices, the redirect test, and removing hours.
    @MainActor
    func testMainScreen() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        allowNotifications()
        XCTAssert(app.buttons["I had a takeaway"].waitForExistence(timeout: 30))
        shoot("a-main")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Each skipped takeaway saves'")).firstMatch.tap()
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["Increment"].firstMatch.tap()
        XCTAssert(app.staticTexts["Indian, £10.16 x 2"].waitForExistence(timeout: 5))
        shoot("b-saving")
        app.buttons["Done"].tap()
        app.buttons["My reason, meals and nudge"].tap()
        XCTAssert(app.switches["Ask me what's for dinner"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        // The first choice is free, and taking hours away after that is not.
        app.swipeUp()
        app.buttons["Save"].tap()
        app.swipeDown()
        app.switches["Monday"].switches.firstMatch.tap()
        app.swipeUp()
        XCTAssert(app.staticTexts["You're removing blocked hours, so the old ones stay for 24 more hours."].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'The hours you removed stay blocked until'")).firstMatch.waitForExistence(timeout: 5))

        // Nothing opens the check here, so the test has to report that.
        app.buttons["Test the redirect"].tap()
                XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssert(app.staticTexts["The redirect didn't run."].waitForExistence(timeout: 15))
        shoot("c-stopped")
    }

    @MainActor
    func testBlockedScreen() throws {
        let app = XCUIApplication()
        // Blocks all day, every day.
        let rules = #"{"all":[{"schedule":{"days":[1,2,3,4,5,6,7],"start":0,"end":0}}],"chosen":true}"#
        app.launchArguments = ["-rules", "<" + rules.utf8.map { String(format: "%02x", $0) }.joined() + ">"]
        app.launch()
        allowNotifications()
        XCTAssert(app.staticTexts["No takeaway right now"].waitForExistence(timeout: 30))
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Blocked until'")).firstMatch.waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["Save"].exists)
        shoot("e-blocked-empty")

        app.buttons["Add your reason and meals"].tap()
        for (field, text) in [("My reason", "I want to be able to afford a weekend away"), ("Meal 1", "Pasta and pesto"), ("Meal 2", "Eggs on toast")] {
            let box = app.descendants(matching: .any).matching(NSPredicate(format: "placeholderValue == %@", field)).firstMatch
            XCTAssert(box.waitForExistence(timeout: 5), field)
            box.tap()
            box.typeText(text)
        }
        shoot("d-plan")
        app.buttons["Done"].firstMatch.tap()
        XCTAssert(app.staticTexts["Pasta and pesto"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["I want to be able to afford a weekend away"].exists)
        shoot("f-blocked")
    }

    @MainActor
    private func allowNotifications() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 8) { allow.tap() }
    }

    /// Makes a hidden passcode the way a person would, leaving the app while it is read out.
    @MainActor
    func testMakingAHiddenPasscode() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        allowNotifications()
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
