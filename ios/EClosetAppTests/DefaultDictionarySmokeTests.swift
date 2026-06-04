import XCTest
@testable import EClosetApp

final class DefaultDictionarySmokeTests: XCTestCase {
    func testFallbackDefaultsContainRequiredInventoryValues() {
        XCTAssertFalse(DefaultDictionaries.categories.isEmpty)
        XCTAssertTrue(DefaultDictionaries.seasons.contains { $0.id == "winter" })
        XCTAssertTrue(DefaultDictionaries.fitStatuses.contains { $0.label == "未知" })
        XCTAssertTrue(DefaultDictionaries.garmentStates.contains { $0.label == "在衣橱" })
    }
}
