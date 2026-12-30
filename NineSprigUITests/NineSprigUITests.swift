import XCTest

final class NineSprigUITests: XCTestCase {
    @MainActor
    func testExample() {
        let app = XCUIApplication()
        app.launch()
        let demo = app.buttons["Try an example"]
        XCTAssertTrue(demo.waitForExistence(timeout:5))
        demo.tap()
        app.buttons["Hint"].tap()
        XCTAssertTrue(app.buttons.containing(NSPredicate(format:"label CONTAINS 'One swap can fix both rows'")).firstMatch.exists)
        app.descendants(matching:.any)["card-S10"].tap()
        app.descendants(matching:.any)["card-H6"].tap()
        XCTAssertTrue(app.staticTexts["Puzzle solved!"].waitForExistence(timeout:4))
        XCTAssertTrue(app.staticTexts["10 moves"].exists)
        app.buttons["Got it"].tap()
        XCTAssertTrue(demo.waitForExistence(timeout:3))
    }

    @MainActor
    func testLaunchPerformance() {
        measure(metrics:[XCTApplicationLaunchMetric()]) { XCUIApplication().launch() }
    }
}
