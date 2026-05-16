import XCTest
@testable import decorateHelper

final class DimensionsTests: XCTestCase {
    func testSizeInMeters() {
        let d = Dimensions(widthCm: 120, depthCm: 60, heightCm: 75)
        let m = d.sizeInMeters()
        XCTAssertEqual(m.x, 1.2, accuracy: 0.001)
        XCTAssertEqual(m.y, 0.75, accuracy: 0.001)
        XCTAssertEqual(m.z, 0.6, accuracy: 0.001)
    }
}
