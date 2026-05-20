import XCTest
@testable import EClosetApp

final class StateTransitionModelTests: XCTestCase {
    func testHistoryURLUsesLimitAndOffset() {
        let client = APIClient(baseURL: URL(string: "http://localhost:3000")!)
        let url = client.garmentStateHistoryURL(garmentId: "garment-1", limit: 25, offset: 50)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        XCTAssertEqual(url.path, "/v1/garments/garment-1/state-history")
        XCTAssertEqual(value(named: "limit", in: items), "25")
        XCTAssertEqual(value(named: "offset", in: items), "50")
    }

    func testTransitionRequestEncodesStateAndNote() throws {
        let request = GarmentStateTransitionRequest(newState: .toWash, note: "  Muddy cuffs  ")
        let dictionary = try encodedDictionary(request)

        XCTAssertEqual(dictionary["newState"] as? String, GarmentLifecycleState.toWash.rawValue)
        XCTAssertEqual(dictionary["note"] as? String, "Muddy cuffs")
    }

    func testTransitionRequestOmitsWhitespaceOnlyNote() throws {
        let request = GarmentStateTransitionRequest(newState: .lentOut, note: "   \n  ")
        let dictionary = try encodedDictionary(request)

        XCTAssertEqual(dictionary["newState"] as? String, GarmentLifecycleState.lentOut.rawValue)
        XCTAssertNil(dictionary["note"])
    }

    func testTransitionResponseDecodesRecentHistory() throws {
        let response = try decoder.decode(GarmentStateTransitionResponse.self, from: transitionResponseJSON)

        XCTAssertEqual(response.garment.currentState, .toWash)
        XCTAssertEqual(response.recentHistory.count, 1)
        XCTAssertEqual(response.recentHistory.first?.previousState, .inCloset)
        XCTAssertEqual(response.recentHistory.first?.newState, .toWash)
        XCTAssertEqual(response.recentHistory.first?.actorDisplayName, "Parent")
        XCTAssertEqual(response.recentHistory.first?.note, "Muddy cuffs")
        XCTAssertEqual(response.total, 3)
        XCTAssertTrue(response.hasMore)
    }

    func testHistoryResponseDecodesNullablePreviousStateAndNote() throws {
        let response = try decoder.decode(GarmentStateHistoryResponse.self, from: historyResponseJSON)

        XCTAssertEqual(response.garmentId, "garment-1")
        XCTAssertNil(response.history.first?.previousState)
        XCTAssertNil(response.history.first?.note)
        XCTAssertEqual(response.history.first?.newState, .inCloset)
    }

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func encodedDictionary<T: Encodable>(_ value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func value(named name: String, in items: [URLQueryItem]) -> String? {
        items.first { $0.name == name }?.value
    }

    private var transitionResponseJSON: Data {
        """
        {
          "garment": {
            "id": "garment-1",
            "householdId": "household-1",
            "familyMemberId": "member-1",
            "storageNodeId": "storage-1",
            "name": "Rain Coat",
            "categoryKey": "outerwear",
            "seasonKeys": ["autumn", "winter"],
            "sizeNote": "120",
            "fitStatus": "Fits",
            "currentState": "ToWash",
            "ownerDisplayName": "Alex",
            "storageFullPath": "Main Bedroom / Wardrobe / Drawer A",
            "images": [],
            "createdAt": "2026-05-20T00:00:00Z",
            "updatedAt": "2026-05-20T00:10:00Z",
            "version": 2
          },
          "recentHistory": [
            {
              "id": "history-1",
              "householdId": "household-1",
              "garmentId": "garment-1",
              "previousState": "InCloset",
              "newState": "ToWash",
              "actorUserId": "user-1",
              "actorDisplayName": "Parent",
              "note": "Muddy cuffs",
              "changedAt": "2026-05-20T00:10:00Z"
            }
          ],
          "total": 3,
          "hasMore": true
        }
        """.data(using: .utf8)!
    }

    private var historyResponseJSON: Data {
        """
        {
          "garmentId": "garment-1",
          "history": [
            {
              "id": "history-0",
              "householdId": "household-1",
              "garmentId": "garment-1",
              "previousState": null,
              "newState": "InCloset",
              "actorUserId": null,
              "actorDisplayName": "Parent",
              "note": null,
              "changedAt": "2026-05-20T00:00:00Z"
            }
          ],
          "total": 1,
          "hasMore": false
        }
        """.data(using: .utf8)!
    }
}
