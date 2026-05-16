import XCTest
@testable import decorateHelper

@MainActor
final class FurnitureCatalogTests: XCTestCase {
    func testCatalogItems() {
        let catalog = FurnitureCatalog.shared
        let table = catalog.item(for: .table)
        XCTAssertNotNil(table)
        XCTAssertEqual(table?.dimensions.widthCm, 120)
        XCTAssertEqual(table?.dimensions.heightCm, 75)

        let chair = catalog.item(for: .chair)
        XCTAssertNotNil(chair)
        XCTAssertEqual(chair?.dimensions.widthCm, 45)

        let entity = table?.buildEntity()
        XCTAssertNotNil(entity)
    }
}
