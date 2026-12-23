import XCTest

final class HiddenCodeTests: XCTestCase {
    /// Choosing a goal, putting money aside, and keeping a meal.
    @MainActor
    func testGoalAndDiary() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        allowNotifications()
        XCTAssert(app.buttons["Choose a goal"].waitForExistence(timeout: 30))
        shoot("a-empty")
        app.buttons["Choose a goal"].tap()
        XCTAssert(app.buttons["Concert tickets"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        app.buttons["Concert tickets"].tap()
        type("80", into: "Your amount", app)
        shoot("b-goal")
        app.swipeUp()
        app.buttons["Save"].firstMatch.tap()
        XCTAssert(app.staticTexts["£80 to go"].waitForExistence(timeout: 5))

        // Counted by hand, then taken back by having one after all.
        app.buttons["I skipped a takeaway"].tap()
        XCTAssert(app.buttons["Put money aside"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["I skipped a takeaway"].exists)
        app.buttons["I had a takeaway"].tap()
        app.buttons["Save"].firstMatch.tap()
        XCTAssert(app.staticTexts["£10.16"].waitForExistence(timeout: 5))

        for name in ["Chilli and rice", "Eggs on toast"] {
            XCTAssert(app.buttons["Photograph a meal"].waitForExistence(timeout: 5))
            app.buttons["Photograph a meal"].tap()
            choosePhoto(name == "Eggs on toast" ? 1 : 0, app)
            type(name, into: "What was it?", app)
            if name == "Eggs on toast" { shoot("c-meal") }
            app.swipeUp()
            if name == "Chilli and rice" { app.switches["I'd have had a takeaway instead"].switches.firstMatch.tap() }
            app.buttons["Save"].firstMatch.tap()
            if name == "Chilli and rice" {
                // That night now counts as skipped, so the home screen offers to put the money aside.
                XCTAssert(app.buttons["Put money aside"].waitForExistence(timeout: 5))
                app.buttons["Put money aside"].tap()
                app.buttons["I've put it aside"].tap()
                XCTAssert(app.staticTexts["£71.44 to go"].waitForExistence(timeout: 5))
            }
        }
        XCTAssert(app.staticTexts["2 of 10 stamps"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2)
        shoot("g-home")
        app.buttons["Meal diary"].tap()
        XCTAssert(app.staticTexts["2 home meals, 1 takeaway"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        shoot("d-diary")
        // The stamp behind this page has a similar label, so take the one in front.
        let meals = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Eggs on toast'"))
        meals.element(boundBy: meals.count - 1).tap()
        XCTAssert(app.buttons["Save to Photos"].waitForExistence(timeout: 5))
        app.buttons["Save to Photos"].tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 8) { allow.tap() }
        XCTAssert(app.staticTexts["Saved to Photos."].waitForExistence(timeout: 10))
    }

    /// The saving sum, the redirect test, and removing hours.
    @MainActor
    func testSettings() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        allowNotifications()
        XCTAssert(app.buttons["Settings"].waitForExistence(timeout: 30))
        app.buttons["Settings"].tap()
        XCTAssert(app.buttons["Test the redirect"].waitForExistence(timeout: 5))
        shoot("e-settings")
        app.buttons["What you save"].tap()
        app.buttons["Increment"].firstMatch.tap()
        XCTAssert(app.staticTexts["Indian, £10.16 x 2"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        // Nothing opens the check here, so the test has to report that.
        app.buttons["Test the redirect"].tap()
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssert(app.staticTexts["The redirect didn't run."].waitForExistence(timeout: 15))

        // The first choice is free, and taking hours away after that is not.
        app.buttons["Blocked days and hours"].tap()
        XCTAssert(app.switches["Monday"].waitForExistence(timeout: 5))
        app.swipeUp()
        app.buttons["Save"].tap()
        app.swipeDown()
        // Run during the default hours, that choice starts a block straight away, which locks this page.
        Thread.sleep(forTimeInterval: 3)
        if !app.switches["Monday"].isEnabled { return }
        // Each day can have its own hours.
        app.switches["Different hours each day"].switches.firstMatch.tap()
        app.swipeUp()
        shoot("e-separate-hours")
        app.swipeDown()
        app.swipeDown()
        app.switches["Different hours each day"].switches.firstMatch.tap()
        app.switches["Monday"].switches.firstMatch.tap()
        app.swipeUp()
        XCTAssert(app.staticTexts["You're removing blocked hours, so the old ones stay for 24 more hours."].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'The hours you removed stay blocked until'")).firstMatch.waitForExistence(timeout: 5))
    }

    /// Part-way through a goal, with a block running all day, every day. Hours can't be changed.
    @MainActor
    func testBlockedScreen() throws {
        let app = XCUIApplication()
        let plan = #"{"reason":"","meals":["Pasta and pesto","eggs on toast",""],"nudges":true}"#
        app.launchArguments = data("savings", savings("weekend", "A weekend away")) + data("plan", plan)
            + data("rules", #"{"all":[{"schedule":{"days":[1,2,3,4,5,6,7],"start":0,"end":0}}],"chosen":true}"#)
        app.launch()
        allowNotifications()
        XCTAssert(app.staticTexts["This, or a curry?"].waitForExistence(timeout: 30))
        Thread.sleep(forTimeInterval: 2)
        shoot("f-blocked")
        app.buttons["Goal and stamps"].tap()
        XCTAssert(app.staticTexts["0 of 10 stamps"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2)
        shoot("h-progress")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Blocked until'")).firstMatch.tap()
        XCTAssert(app.staticTexts["This, or a curry?"].waitForExistence(timeout: 5))

        // Ordinary sites open during a block, and delivery sites don't.
        app.swipeUp()
        app.buttons["Browse the web"].tap()
        let address = app.textFields["Search or type an address"]
        XCTAssert(address.waitForExistence(timeout: 5))
        address.tap()
        address.typeText("example.com\n")
        XCTAssert(app.webViews.staticTexts["Example Domain"].waitForExistence(timeout: 30))
        shoot("i-browser")
        address.tap()
        address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40) + "deliveroo.co.uk\n")
        XCTAssert(app.staticTexts["Delivery sites are shut during your blocked hours."].waitForExistence(timeout: 10))
        shoot("i-browser-shut")
        app.buttons["Close"].tap()
        app.swipeDown()
        app.buttons["Settings"].tap()
        app.buttons["Blocked days and hours"].tap()
        XCTAssert(app.switches["Monday"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Monday"].isEnabled)
    }

    /// Pictures of the home screen for every goal.
    @MainActor
    func testEveryGoal() throws {
        for (picture, name) in [("weekend", "A weekend away"), ("concert", "Concert tickets"), ("headphones", "New headphones"), ("shoes", "New shoes"), ("coat", "A new coat"), ("bag", "A new bag")] {
            let app = XCUIApplication()
            app.launchArguments = data("savings", savings(picture, name))
            app.launch()
            allowNotifications(wait: picture == "weekend" ? 8 : 1)
            XCTAssert(app.staticTexts["£156 to go"].waitForExistence(timeout: 30), picture)
            Thread.sleep(forTimeInterval: 2)
            shoot("goal-\(picture)")
        }
    }

    /// £144 of £300 put aside, two skipped takeaways waiting, £36 spent this month, nine days in.
    private func savings(_ picture: String, _ name: String) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        let today = calendar.startOfDay(for: .now.addingTimeInterval(-5 * 3600))
        func day(_ ago: Int) -> Double { calendar.date(byAdding: .day, value: -ago, to: today)!.timeIntervalSinceReferenceDate }
        let now = Date.now.timeIntervalSinceReferenceDate
        return """
        {"avoided":[\(day(1)),12,\(day(2)),12],"settled":[],"since":\(day(9)),"goal":{"name":"\(name)","target":300,"picture":"\(picture)"},\
        "putAside":[{"id":"\(UUID())","date":\(day(3)),"amount":144}],"spent":[{"id":"\(UUID())","date":\(now),"amount":36}]}
        """
    }

    /// A launch argument that stands in for something the app saved earlier.
    private func data(_ key: String, _ json: String) -> [String] {
        ["-" + key, "<" + json.utf8.map { String(format: "%02x", $0) }.joined() + ">"]
    }

    @MainActor
    private func type(_ text: String, into field: String, _ app: XCUIApplication) {
        let box = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", field)).firstMatch
        XCTAssert(box.waitForExistence(timeout: 10), field)
        box.tap()
        box.typeText(text)
    }

    @MainActor
    private func choosePhoto(_ index: Int, _ app: XCUIApplication) {
        app.buttons["Choose from Photos"].tap()
        let photos = app.scrollViews.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'"))
        XCTAssert(photos.firstMatch.waitForExistence(timeout: 20), "photo picker")
        photos.element(boundBy: index).tap()
    }

    @MainActor
    private func allowNotifications(wait: TimeInterval = 8) {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: wait) { allow.tap() }
    }

    /// Makes a hidden passcode the way a person would, leaving the app while it is read out.
    @MainActor
    func testMakingAHiddenPasscode() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        allowNotifications()
        XCTAssert(app.buttons["Settings"].waitForExistence(timeout: 30))
        app.buttons["Settings"].tap()
        XCTAssert(app.buttons["Hidden passcode"].waitForExistence(timeout: 5))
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

        // Stopping before anything is read out leaves nothing behind.
        app.buttons["Cancel"].tap()
        XCTAssert(app.buttons["Make a hidden passcode"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Locked until'")).firstMatch.exists)
        app.buttons["Make a hidden passcode"].tap()
        app.buttons["Next"].tap()
        XCTAssert(app.buttons["Copy backup"].waitForExistence(timeout: 60))
        app.buttons["Copy backup"].tap()
        shoot("4-backup")
        app.buttons["I've emailed it, next"].tap()
        XCTAssert(app.buttons["Start and open Settings"].waitForExistence(timeout: 10))
        shoot("5-read")
        app.buttons["Start and open Settings"].tap()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssert(settings.wait(for: .runningForeground, timeout: 30), "Settings didn't open")
        Thread.sleep(forTimeInterval: 3)
        shoot("9-settings")
        app.activate()
        let reading = app.staticTexts["Reading now. Go to Settings."]
        XCTAssert(reading.waitForExistence(timeout: 120))
        shoot("6-reading")

        // The reading must carry on, and finish, while another app is open.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 45)
        app.activate()
        XCTAssert(reading.exists, "stopped early")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 90)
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
