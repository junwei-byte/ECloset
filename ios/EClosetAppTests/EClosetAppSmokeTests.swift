import XCTest
@testable import EClosetApp

@MainActor
final class EClosetAppSmokeTests: XCTestCase {
    func testRootShellCanBeConstructed() {
        let view = RootShellView(apiClient: .preview)
        XCTAssertNotNil(view)
    }

    func testStorageRootCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = StorageRootView(apiClient: .preview, sessionStore: sessionStore)
        XCTAssertNotNil(view)
    }

    func testStorageRootInitialSelectionCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = StorageRootView(apiClient: .preview, sessionStore: sessionStore, initialSelectedNodeID: "storage-1")
        XCTAssertNotNil(view)
    }

    func testGarmentRecentListCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = GarmentsRecentListView(apiClient: .preview, sessionStore: sessionStore)
        XCTAssertNotNil(view)
    }

    func testInventorySearchCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = InventorySearchView(apiClient: .preview, sessionStore: sessionStore)
        XCTAssertNotNil(view)
    }

    func testReviewRootCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = ReviewRootView(apiClient: .preview, sessionStore: sessionStore)
        XCTAssertNotNil(view)
    }

    func testReviewMemberDetailCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = ReviewMemberDetailView(
            member: .smokeFixture,
            apiClient: .preview,
            sessionStore: sessionStore,
            onChanged: {}
        )
        XCTAssertNotNil(view)
    }

    func testGarmentFormCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = GarmentFormView(
            mode: .create,
            preselectedStorageNodeId: nil,
            apiClient: .preview,
            sessionStore: sessionStore,
            onSaved: { _ in }
        )
        XCTAssertNotNil(view)
    }

    func testGarmentDetailCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = GarmentDetailView(
            garment: .smokeFixture,
            apiClient: .preview,
            sessionStore: sessionStore,
            onChanged: {}
        )
        XCTAssertNotNil(view)
    }

    func testGarmentStateHistoryCanBeConstructed() {
        let sessionStore = SessionStore(apiClient: .preview)
        let view = GarmentStateHistoryView(
            garmentId: "garment-1",
            apiClient: .preview,
            sessionStore: sessionStore
        )
        XCTAssertNotNil(view)
    }
}

private extension Garment {
    static let smokeFixture = Garment(
        id: "garment-1",
        householdId: "household-1",
        familyMemberId: "member-1",
        storageNodeId: "storage-1",
        name: "T-shirt",
        categoryKey: "tops",
        seasonKeys: ["spring"],
        sizeNote: nil,
        fitStatus: .fits,
        currentState: .inCloset,
        ownerDisplayName: "Child",
        storageFullPath: "Wardrobe / Drawer",
        images: [],
        createdAt: Date(timeIntervalSince1970: 0),
        updatedAt: Date(timeIntervalSince1970: 0),
        version: 1
    )
}

private extension ReviewMemberSummary {
    static let smokeFixture = ReviewMemberSummary(
        id: "member-1",
        displayName: "Child",
        totalGarmentCount: 4,
        pendingGarmentCount: 2,
        topPendingReasons: [
            ReviewPendingReasonSummary(key: .tooSmall, label: "偏小", severity: 2, count: 1),
            ReviewPendingReasonSummary(key: .toWash, label: "待洗", severity: 3, count: 1)
        ]
    )
}
