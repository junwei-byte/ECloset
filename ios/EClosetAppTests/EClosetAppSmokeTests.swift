import XCTest
@testable import EClosetApp

final class EClosetAppSmokeTests: XCTestCase {
    func testRootShellCanBeConstructed() {
        let view = RootShellView(apiClient: .preview)
        XCTAssertNotNil(view)
    }
}
