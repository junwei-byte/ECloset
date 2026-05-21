import XCTest
@testable import EClosetApp

final class ReviewModelTests: XCTestCase {
    func testReviewGarmentsURLUsesStructuredQueryItems() {
        let client = APIClient(baseURL: URL(string: "http://localhost:3000")!)
        let query = ReviewGarmentQuery(
            mode: .all,
            seasonKeys: ["winter", "autumn"],
            fitStatus: .tooSmall,
            categoryKey: "outerwear",
            storageNodeId: "node-2",
            limit: 25,
            offset: 50
        )

        let url = client.reviewGarmentsURL(memberId: "member-1", query: query)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        XCTAssertEqual(url.path, "/v1/review/members/member-1/garments")
        XCTAssertEqual(value(named: "mode", in: items), ReviewMode.all.rawValue)
        XCTAssertEqual(values(named: "seasonKeys", in: items), ["autumn", "winter"])
        XCTAssertEqual(value(named: "fitStatus", in: items), GarmentFitStatus.tooSmall.rawValue)
        XCTAssertEqual(value(named: "categoryKey", in: items), "outerwear")
        XCTAssertEqual(value(named: "storageNodeId", in: items), "node-2")
        XCTAssertEqual(value(named: "limit", in: items), "25")
        XCTAssertEqual(value(named: "offset", in: items), "50")
        XCTAssertNil(value(named: "sort", in: items))
        XCTAssertNil(value(named: "includeDescendants", in: items))
    }

    func testMemberSummaryResponseDecodesPendingReasonCounts() throws {
        let response = try decoder.decode(ReviewMemberSummaryResponse.self, from: memberSummaryJSON)

        XCTAssertEqual(response.members.first?.displayName, "Alex")
        XCTAssertEqual(response.members.first?.totalGarmentCount, 42)
        XCTAssertEqual(response.members.first?.pendingGarmentCount, 12)
        XCTAssertEqual(response.members.first?.topPendingReasons.first?.key, .tooSmall)
        XCTAssertEqual(response.members.first?.topPendingReasons.first?.label, "偏小")
        XCTAssertEqual(response.members.first?.topPendingReasons.first?.severity, 2)
        XCTAssertEqual(response.members.first?.topPendingReasons.first?.count, 5)
    }

    func testReviewGarmentListResponseDecodesReasonsAndGarmentFields() throws {
        let response = try decoder.decode(ReviewGarmentListResponse.self, from: garmentListJSON)

        XCTAssertEqual(response.total, 1)
        XCTAssertEqual(response.limit, 50)
        XCTAssertEqual(response.offset, 0)
        XCTAssertFalse(response.hasMore)
        XCTAssertEqual(response.items.first?.name, "Rain Coat")
        XCTAssertEqual(response.items.first?.fitStatus, .unknown)
        XCTAssertEqual(response.items.first?.currentState, .toWash)
        XCTAssertEqual(response.items.first?.pendingReasons.map(\.key), [.toWash, .unknownFit])
        XCTAssertEqual(response.items.first?.garment.storageFullPath, "Main Bedroom / Wardrobe / Drawer A")
    }

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func value(named name: String, in items: [URLQueryItem]) -> String? {
        items.first { $0.name == name }?.value
    }

    private func values(named name: String, in items: [URLQueryItem]) -> [String] {
        items.filter { $0.name == name }.compactMap(\.value).sorted()
    }

    private var memberSummaryJSON: Data {
        """
        {
          "members": [
            {
              "id": "member-1",
              "displayName": "Alex",
              "totalGarmentCount": 42,
              "pendingGarmentCount": 12,
              "topPendingReasons": [
                { "key": "too_small", "label": "偏小", "severity": 2, "count": 5 },
                { "key": "to_wash", "label": "待洗", "severity": 3, "count": 3 },
                { "key": "declutter_candidate", "label": "断舍离", "severity": 1, "count": 2 }
              ]
            }
          ]
        }
        """.data(using: .utf8)!
    }

    private var garmentListJSON: Data {
        """
        {
          "items": [
            {
              "id": "garment-1",
              "householdId": "household-1",
              "familyMemberId": "member-1",
              "storageNodeId": "node-1",
              "name": "Rain Coat",
              "categoryKey": "outerwear",
              "seasonKeys": ["autumn", "winter"],
              "sizeNote": "120",
              "fitStatus": "Unknown",
              "currentState": "ToWash",
              "ownerDisplayName": "Alex",
              "storageFullPath": "Main Bedroom / Wardrobe / Drawer A",
              "images": [],
              "createdAt": "2026-05-20T00:00:00Z",
              "updatedAt": "2026-05-20T00:10:00Z",
              "version": 2,
              "pendingReasons": [
                { "key": "to_wash", "label": "待洗", "severity": 3 },
                { "key": "unknown_fit", "label": "未知合身", "severity": 6 }
              ]
            }
          ],
          "total": 1,
          "limit": 50,
          "offset": 0,
          "hasMore": false
        }
        """.data(using: .utf8)!
    }
}

