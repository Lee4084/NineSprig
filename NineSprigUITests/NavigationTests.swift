import XCTest

@MainActor
final class NavigationTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launch()
    }

    private func button(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    private func tap(_ element: XCUIElement, _ name: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 4), "Missing \(name)")
        XCTAssertTrue(element.isHittable, "Blocked \(name)")
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func open(_ title: String) {
        tap(button(title), title)
    }

    private func back(_ title: String) {
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 3), "Expected \(title)")
        let back = app.buttons["nav.back"]
        tap(back, "Back from \(title)")
        XCTAssertTrue(app.staticTexts[title].waitForNonExistence(timeout: 3), "Still on \(title)")
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    func testCollectionReturn() {
        open("Collection")
        open("Stats")
        capture("P15")
        back("Stats")
        open("Badges")
        capture("P16")
        back("Badges")
        open("Badges")
        open("Midnight")
        back("Card backs")
        back("Badges")
        open("Card backs")
        back("Card backs")
        open("Stats")
        open("Practice mistakes")
        back("Practice mistakes")
        back("Stats")
        XCTAssertTrue(button("Badges").exists)
        capture("P04-return")
    }

    func testSettingsReturn() {
        open("Settings")
        back("Settings")
        open("Settings")
        open("Privacy")
        back("Privacy")
        open("How to play")
        back("How to play")
        back("Settings")
        XCTAssertTrue(button("Try an example").exists)
        capture("P01-return")
    }

    func testHelpPauseAndClose() {
        open("How to play")
        open("Mini Melds")
        open("Got it")
        back("How to play")
        open("Try an example")
        open("How to play")
        back("How to play")
        open("Pause")
        open("How to play")
        back("How to play")
        open("Resume")
        open("Pause")
        open("Close")
        XCTAssertTrue(button("Try an example").waitForExistence(timeout: 3))
    }
}
