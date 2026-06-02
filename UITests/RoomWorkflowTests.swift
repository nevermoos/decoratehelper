import XCTest

@MainActor
final class RoomWorkflowTests: XCTestCase {
    func testSunlightExampleChangesFromDaylightToNight() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["装修助手"].waitForExistence(timeout: 5))
        attachScreen("room-studio", app: app)
        app.buttons["sunlight.example"].tap()
        XCTAssertTrue(app.staticTexts["深圳 · 南向窗"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["此时有直射日照"].waitForExistence(timeout: 5))
        attachScreen("sunlight-demo", app: app)
        let clock = app.sliders["sunlight.clock"]
        XCTAssertTrue(clock.exists)
        clock.adjust(toNormalizedSliderPosition: 0)
        XCTAssertTrue(app.staticTexts["太阳在地平线以下"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["地面投影"].exists)
        app.buttons["完成"].tap()
        XCTAssertTrue(app.staticTexts["装修助手"].exists)
    }

    func testSimulatorKeepsExampleReachableWhenLiveARIsUnavailable() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["room.start.sunlight"].tap()
        XCTAssertTrue(app.staticTexts["需要支持 ARKit 的设备"].waitForExistence(timeout: 5))
        app.buttons["试用日照示例"].tap()
        XCTAssertTrue(app.staticTexts["深圳 · 南向窗"].waitForExistence(timeout: 5))
    }

    private func attachScreen(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
