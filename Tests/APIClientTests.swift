import XCTest
import UIKit
@testable import decorateHelper

final class APIClientTests: XCTestCase {
    func testMockReturnsOriginalImage() async {
        let config = APIClientConfig(
            baseURL: URL(string: "https://example.com/ai/enhance")!,
            apiKey: "",
            useMock: true
        )
        let client = APIClient(config: config)
        let image = UIImage(systemName: "star") ?? UIImage()
        let result = try? await client.enhance(image)
        XCTAssertNotNil(result)
        // mock 模式应直接返回原始图片（同一实例）。
        XCTAssertTrue(result === image)
    }
}
