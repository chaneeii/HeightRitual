import XCTest

/// The hidden developer page and the exhibition's life story, phone and wall. Runs only with
/// TEST_RUNNER_SCREENSHOT_DIR set.
final class ExhibitScreenshots: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL?

    override func setUpWithError() throws {
        guard let path = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else {
            throw XCTSkip("SCREENSHOT_DIR not set")
        }
        folder = URL(fileURLWithPath: path)
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-UITestRoute"]
    }

    func testCaptureLifeStory() {
        app.launch()
        if app.buttons["Set up later"].waitForExistence(timeout: 3) { app.buttons["Set up later"].tap() }
        pause(1.5)
        openDeveloperPage()
        save("X1-developer")
        app.buttons["Play Nora's life story"].tap()
        pause(2)
        XCTAssertTrue(app.staticTexts["Nora's growth"].waitForExistence(timeout: 3))
        save("X2-phone")
        app.buttons["Debug: show the wall"].firstMatch.tap()
        pause(1)
        // From the first record on: Left goes round to the last one, Right comes back.
        for _ in 0..<3 { pad("Left"); pause(0.6) }
        for index in 0..<13 { pad("Right"); pause(2.8); save("X3-wall-\(index)") }
        pad("Confirm"); pause(1); save("X4-wall-plays-on")
        pad("Back"); pause(1.5)
        app.buttons["Debug: show the wall"].firstMatch.tap()
        pause(1); save("X5-home")

        openDeveloperPage()
        app.switches["Show background"].firstMatch.switches.firstMatch.tap()
        app.switches["Auto play"].firstMatch.switches.firstMatch.tap()
        pause(0.5); save("X6-developer-changed")
        app.buttons["Play Nora's life story"].tap()
        pause(7); save("X6-auto-play-off")
        XCTAssertTrue(app.staticTexts["First record"].exists, "does not go on by itself")
        app.buttons["Debug: show the wall"].firstMatch.tap()
        pause(1); save("X6-background")
        pad("Left"); pause(2); save("X6-background-last")
        pad("Back"); pause(1.5)
        app.buttons["Debug: show the wall"].firstMatch.tap(); pause(1)
        // The simulator keeps settings between runs: back to the defaults.
        openDeveloperPage()
        for name in ["Auto play", "Show background"] { app.switches[name].firstMatch.switches.firstMatch.tap() }
    }

    private func openDeveloperPage() {
        app.buttons["Settings"].firstMatch.tap()
        let version = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Version '")).firstMatch
        for _ in 0..<6 where !(version.exists && version.isHittable) { app.swipeUp() }
        version.tap(withNumberOfTaps: 5, numberOfTouches: 1)
        XCTAssertTrue(app.buttons["Play Nora's life story"].waitForExistence(timeout: 3))
        pause(0.7)
    }

    private func pad(_ name: String) { app.buttons["Debug pad \(name)"].firstMatch.tap() }
    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private func save(_ name: String) {
        guard let folder else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }
}
