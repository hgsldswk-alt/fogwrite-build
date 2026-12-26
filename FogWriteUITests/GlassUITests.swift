import XCTest

@MainActor
final class GlassUITests: XCTestCase {
    private func keep(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["write"].waitForExistence(timeout: 30))
        return app
    }

    private func draw(_ app: XCUIApplication) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.48))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.56))
        from.press(forDuration: 0.1, thenDragTo: to)
    }

    func testWriteDrawAndBreathe() {
        let app = launch()
        keep(app, "store-01-fogged")
        app.buttons["write"].tap()
        sleep(5)
        keep(app, "store-02-written")
        draw(app)
        sleep(3)
        keep(app, "store-03-drawn")
        app.buttons["breath"].tap()
        app.buttons["doll"].tap()
        sleep(2)
        keep(app, "store-04-fresh")
    }

    func testReviewDemo() {
        let app = launch()
        app.buttons["write"].tap()
        sleep(4)
        draw(app)
        app.buttons["breath"].tap()
        sleep(2)
        app.buttons["write"].tap()
        sleep(4)
    }
}
