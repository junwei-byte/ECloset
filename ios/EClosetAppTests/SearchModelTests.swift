import XCTest
@testable import EClosetApp

final class SearchModelTests: XCTestCase {
    func testSearchURLUsesStructuredQueryItems() {
        let client = APIClient(baseURL: URL(string: "http://localhost:3000")!)
        let query = GarmentSearchQuery(
            keyword: " rain coat ",
            ownerId: "member-1",
            categoryKey: "outerwear",
            seasonKeys: ["winter", "autumn"],
            state: .inCloset,
            fitStatus: .fits,
            storageNodeId: "node-2",
            limit: 25
        )

        let url = client.searchGarmentsURL(query: query)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        XCTAssertEqual(value(named: "q", in: items), "rain coat")
        XCTAssertEqual(value(named: "ownerId", in: items), "member-1")
        XCTAssertEqual(value(named: "categoryKey", in: items), "outerwear")
        XCTAssertEqual(values(named: "seasonKeys", in: items), ["autumn", "winter"])
        XCTAssertEqual(value(named: "state", in: items), GarmentLifecycleState.inCloset.rawValue)
        XCTAssertEqual(value(named: "fitStatus", in: items), GarmentFitStatus.fits.rawValue)
        XCTAssertEqual(value(named: "storageNodeId", in: items), "node-2")
        XCTAssertEqual(value(named: "limit", in: items), "25")
    }

    func testSearchResponseDecodesStoragePath() throws {
        let json = """
        {
          "garments": [
            {
              "id": "garment-1",
              "householdId": "household-1",
              "familyMemberId": "member-1",
              "storageNodeId": "node-1",
              "name": "Rain Coat",
              "categoryKey": "outerwear",
              "seasonKeys": ["autumn", "winter"],
              "sizeNote": "120",
              "fitStatus": "Fits",
              "currentState": "InCloset",
              "ownerDisplayName": "Alex",
              "storageFullPath": "Main Bedroom / Wardrobe / Drawer A",
              "images": [],
              "createdAt": "2026-05-20T00:00:00Z",
              "updatedAt": "2026-05-20T00:00:00Z",
              "version": 1
            }
          ],
          "total": 1
        }
        """.data(using: .utf8)!

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(GarmentSearchResponse.self, from: json)

        XCTAssertEqual(response.total, 1)
        XCTAssertEqual(response.garments.first?.storageFullPath, "Main Bedroom / Wardrobe / Drawer A")
    }

    private func value(named name: String, in items: [URLQueryItem]) -> String? {
        items.first { $0.name == name }?.value
    }

    private func values(named name: String, in items: [URLQueryItem]) -> [String] {
        items.filter { $0.name == name }.compactMap(\.value).sorted()
    }
}
