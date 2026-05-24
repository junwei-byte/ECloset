import XCTest
import SwiftUI
@testable import EClosetApp

@MainActor
final class ReleaseGoldenPathTests: XCTestCase {
    func testReleaseGoldenPathHouseholdBootstrapDecodesStorageGarmentImageMetadataAndServerVersion() throws {
        let bootstrap = try decoder.decode(HouseholdBootstrap.self, from: releaseBootstrapJSON)
        let imagePayload = try XCTUnwrap(releaseBootstrapImagePayload)

        XCTAssertFalse(bootstrap.needsHouseholdOnboarding)
        XCTAssertEqual(bootstrap.currentUser?.email, "release-parent@example.test")
        XCTAssertEqual(bootstrap.household?.name, "Release Household")
        XCTAssertEqual(bootstrap.membership?.role, .admin)
        XCTAssertEqual(bootstrap.familyMembers?.map(\.displayName), ["Child", "Adult"])
        XCTAssertEqual(bootstrap.storageNodes.map(\.fullPath), ["Main Bedroom", "Main Bedroom / Wardrobe A"])
        XCTAssertEqual(bootstrap.serverVersion, 42)
        XCTAssertEqual(bootstrap.recentGarments.count, 1)

        let garment = try XCTUnwrap(bootstrap.recentGarments.first)
        XCTAssertEqual(garment.name, "Release Rain Coat")
        XCTAssertEqual(garment.ownerDisplayName, "Child")
        XCTAssertEqual(garment.storageFullPath, "Main Bedroom / Wardrobe A")
        XCTAssertEqual(garment.currentState, .toWash)
        XCTAssertEqual(garment.fitStatus, .tooSmall)

        let image = try XCTUnwrap(garment.images?.first)
        XCTAssertEqual(image.objectKey, "fixtures/release/rain-coat-original.jpg")
        XCTAssertEqual(image.thumbnailSmallKey, "fixtures/release/rain-coat-small.jpg")
        XCTAssertEqual(image.thumbnailMediumKey, "fixtures/release/rain-coat-medium.jpg")
        XCTAssertEqual(image.lifecycleState, .active)
        XCTAssertNil(imagePayload["data"])
        XCTAssertNil(imagePayload["buffer"])
        XCTAssertNil(imagePayload["blob"])
    }

    func testReleaseGoldenPathSearchStateAndReviewModelsDecodePhysicalPathAndPendingReasons() throws {
        let search = try decoder.decode(GarmentSearchResponse.self, from: releaseSearchJSON)
        let transition = try decoder.decode(GarmentStateTransitionResponse.self, from: releaseStateTransitionJSON)
        let review = try decoder.decode(ReviewGarmentListResponse.self, from: releaseReviewJSON)

        XCTAssertEqual(search.total, 1)
        XCTAssertEqual(search.garments.first?.storageFullPath, "Main Bedroom / Wardrobe A")
        XCTAssertEqual(search.garments.first?.images?.first?.objectKey, "fixtures/release/rain-coat-original.jpg")

        XCTAssertEqual(transition.garment.currentState, .declutterCandidate)
        XCTAssertEqual(transition.recentHistory.map(\.newState), [.declutterCandidate, .toWash])
        XCTAssertEqual(transition.total, 2)

        XCTAssertEqual(review.items.first?.pendingReasons.map(\.key), [.declutterCandidate, .tooSmall])
        XCTAssertEqual(review.items.first?.garment.storageFullPath, "Main Bedroom / Wardrobe A")
        XCTAssertFalse(review.hasMore)
    }

    func testReleaseGoldenPathAPIURLsCoverSearchStateHistoryAndReviewQueries() {
        let client = APIClient(baseURL: URL(string: "http://localhost:3000")!)
        let searchURL = client.searchGarmentsURL(
            query: GarmentSearchQuery(
                keyword: " rain coat ",
                ownerId: "member-child",
                categoryKey: "outerwear",
                seasonKeys: ["winter", "autumn"],
                state: .toWash,
                fitStatus: .tooSmall,
                storageNodeId: "storage-wardrobe",
                limit: 25
            )
        )
        let historyURL = client.garmentStateHistoryURL(garmentId: "garment-rain-coat", limit: 10, offset: 0)
        let reviewURL = client.reviewGarmentsURL(
            memberId: "member-child",
            query: ReviewGarmentQuery(
                mode: .pending,
                seasonKeys: ["autumn", "winter"],
                fitStatus: .tooSmall,
                categoryKey: "outerwear",
                storageNodeId: "storage-wardrobe",
                limit: 25,
                offset: 0
            )
        )

        XCTAssertEqual(searchURL.path, "/v1/search/garments")
        XCTAssertEqual(value(named: "q", in: searchURL), "rain coat")
        XCTAssertEqual(value(named: "ownerId", in: searchURL), "member-child")
        XCTAssertEqual(values(named: "seasonKeys", in: searchURL), ["autumn", "winter"])
        XCTAssertEqual(value(named: "state", in: searchURL), GarmentLifecycleState.toWash.rawValue)
        XCTAssertEqual(value(named: "fitStatus", in: searchURL), GarmentFitStatus.tooSmall.rawValue)
        XCTAssertEqual(value(named: "storageNodeId", in: searchURL), "storage-wardrobe")

        XCTAssertEqual(historyURL.path, "/v1/garments/garment-rain-coat/state-history")
        XCTAssertEqual(value(named: "limit", in: historyURL), "10")
        XCTAssertEqual(value(named: "offset", in: historyURL), "0")

        XCTAssertEqual(reviewURL.path, "/v1/review/members/member-child/garments")
        XCTAssertEqual(value(named: "mode", in: reviewURL), ReviewMode.pending.rawValue)
        XCTAssertEqual(values(named: "seasonKeys", in: reviewURL), ["autumn", "winter"])
        XCTAssertEqual(value(named: "categoryKey", in: reviewURL), "outerwear")
    }

    func testProtectedImageContentRequestUsesBearerAndRuntimeRoute() async throws {
        var observedRequest: URLRequest?
        let client = makeAPIClient { request in
            observedRequest = request
            return self.httpResponse(for: request, statusCode: 200, body: Data([0x89, 0x50, 0x4E, 0x47]))
        }

        let data = try await client.garmentImageContent(id: "image-rain-coat", accessToken: "access-token")

        XCTAssertEqual(data, Data([0x89, 0x50, 0x4E, 0x47]))
        XCTAssertEqual(observedRequest?.httpMethod, "GET")
        XCTAssertEqual(observedRequest?.url?.path, "/v1/images/image-rain-coat/content")
        XCTAssertEqual(observedRequest?.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")
    }

    func testProtectedImageContentRejectsNonSuccessfulResponses() async throws {
        let client = makeAPIClient { request in
            self.httpResponse(for: request, statusCode: 403, body: Data(#"{"message":"Forbidden"}"#.utf8))
        }

        do {
            _ = try await client.garmentImageContent(id: "image-rain-coat", accessToken: "access-token")
            XCTFail("Expected protected image content request to fail.")
        } catch {
            XCTAssertEqual(error as? APIClientError, .unhealthyResponse)
        }
    }

    func testGarmentPhotoStripUsesProtectedImageLoaderWithoutExposingStorageKeys() throws {
        let apiSource = try sourceFileContents("ios/EClosetApp/Data/APIClient.swift")
        let stripSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentPhotoStripView.swift")
        let detailSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentDetailView.swift")

        XCTAssertTrue(apiSource.contains("func garmentImageContent(id: String, accessToken: String) async throws -> Data"))
        XCTAssertTrue(apiSource.contains("/v1/images/\\(id)/content"))
        XCTAssertTrue(apiSource.contains("Authorization"))
        XCTAssertTrue(stripSource.contains("Image(uiImage: uiImage)"))
        XCTAssertTrue(stripSource.contains("Could not load photo."))
        XCTAssertTrue(stripSource.contains("frame(width: 96, height: 96)"))
        XCTAssertTrue(stripSource.contains("imageLoader(image)"))
        XCTAssertFalse(stripSource.contains("Image(systemName: image.isPrimary ? \"star.fill\" : \"photo\")"))
        XCTAssertFalse(stripSource.contains("objectKey"))
        XCTAssertFalse(stripSource.contains("thumbnailSmallKey"))
        XCTAssertTrue(detailSource.contains("imageLoader: loadImageContent"))
        XCTAssertTrue(detailSource.contains("apiClient.garmentImageContent(id: image.id, accessToken: accessToken)"))
    }

    func testReleaseGoldenPathSurfacesConstructForIPhoneAndIPadBusinessPath() {
        let sessionStore = SessionStore(apiClient: .preview)
        let garment = releaseGarmentFixture
        let member = releaseReviewMemberFixture

        XCTAssertNotNil(RootShellView(apiClient: .preview))
        XCTAssertNotNil(StorageRootView(apiClient: .preview, sessionStore: sessionStore, initialSelectedNodeID: "storage-wardrobe"))
        XCTAssertNotNil(GarmentFormView(mode: .edit(garment), preselectedStorageNodeId: nil, apiClient: .preview, sessionStore: sessionStore) { _ in })
        XCTAssertNotNil(GarmentDetailView(garment: garment, apiClient: .preview, sessionStore: sessionStore, onChanged: {}))
        XCTAssertNotNil(InventorySearchView(apiClient: .preview, sessionStore: sessionStore))
        XCTAssertNotNil(ReviewRootView(apiClient: .preview, sessionStore: sessionStore))
        XCTAssertNotNil(ReviewMemberDetailView(member: member, apiClient: .preview, sessionStore: sessionStore, onChanged: {}))
        XCTAssertNotNil(GarmentStateHistoryView(garmentId: garment.id, apiClient: .preview, sessionStore: sessionStore))
    }

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func value(named name: String, in url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == name }?
            .value
    }

    private func values(named name: String, in url: URL) -> [String] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .filter { $0.name == name }
            .compactMap(\.value)
            .sorted() ?? []
    }

    private func makeAPIClient(handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)) -> APIClient {
        URLProtocolStub.requestHandler = handler
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [URLProtocolStub.self]
        return APIClient(
            baseURL: URL(string: "http://localhost:3000")!,
            session: URLSession(configuration: configuration)
        )
    }

    private func httpResponse(for request: URLRequest, statusCode: Int, body: Data) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/octet-stream"]
        )!
        return (response, body)
    }

    private func sourceFileContents(_ relativePath: String) throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let projectRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let fileURL = projectRoot.appending(path: relativePath)
        return try String(contentsOf: fileURL)
    }

    private var releaseBootstrapImagePayload: [String: Any]? {
        let object = try? JSONSerialization.jsonObject(with: releaseBootstrapJSON) as? [String: Any]
        let garments = object?["recentGarments"] as? [[String: Any]]
        let images = garments?.first?["images"] as? [[String: Any]]
        return images?.first
    }

    private var releaseGarmentFixture: Garment {
        Garment(
            id: "garment-rain-coat",
            householdId: "household-release",
            familyMemberId: "member-child",
            storageNodeId: "storage-wardrobe",
            name: "Release Rain Coat",
            categoryKey: "outerwear",
            seasonKeys: ["autumn", "winter"],
            sizeNote: "120",
            fitStatus: .tooSmall,
            currentState: .toWash,
            ownerDisplayName: "Child",
            storageFullPath: "Main Bedroom / Wardrobe A",
            images: [
                GarmentImage(
                    id: "image-rain-coat",
                    householdId: "household-release",
                    garmentId: "garment-rain-coat",
                    objectKey: "fixtures/release/rain-coat-original.jpg",
                    thumbnailSmallKey: "fixtures/release/rain-coat-small.jpg",
                    thumbnailMediumKey: "fixtures/release/rain-coat-medium.jpg",
                    contentType: "image/jpeg",
                    width: 800,
                    height: 1000,
                    sortOrder: 0,
                    isPrimary: true,
                    lifecycleState: .active,
                    createdAt: Date(timeIntervalSince1970: 0),
                    updatedAt: Date(timeIntervalSince1970: 0),
                    version: 1
                )
            ],
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 60),
            version: 2
        )
    }

    private var releaseReviewMemberFixture: ReviewMemberSummary {
        ReviewMemberSummary(
            id: "member-child",
            displayName: "Child",
            totalGarmentCount: 8,
            pendingGarmentCount: 2,
            topPendingReasons: [
                ReviewPendingReasonSummary(key: .tooSmall, label: "偏小", severity: 2, count: 1),
                ReviewPendingReasonSummary(key: .toWash, label: "待洗", severity: 3, count: 1)
            ]
        )
    }
}

private final class URLProtocolStub: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private let releaseBootstrapJSON = """
{
  "needsHouseholdOnboarding": false,
  "currentUser": {
    "id": "user-release-parent",
    "displayName": "Release Parent",
    "email": "release-parent@example.test",
    "createdAt": "2026-05-21T00:00:00Z",
    "updatedAt": "2026-05-21T00:00:00Z"
  },
  "household": {
    "id": "household-release",
    "name": "Release Household",
    "version": 3,
    "serverVersion": 42
  },
  "membership": {
    "id": "membership-release-admin",
    "householdId": "household-release",
    "userId": "user-release-parent",
    "role": "Admin"
  },
  "familyMembers": [
    {
      "id": "member-child",
      "householdId": "household-release",
      "displayName": "Child",
      "birthYear": 2020,
      "birthMonth": 5,
      "birthMonthKnown": true,
      "avatarColor": "mint",
      "tagKeys": ["child"],
      "sortOrder": 1,
      "archivedAt": null,
      "createdAt": "2026-05-21T00:01:00Z",
      "updatedAt": "2026-05-21T00:01:00Z",
      "version": 1
    },
    {
      "id": "member-adult",
      "householdId": "household-release",
      "displayName": "Adult",
      "birthYear": null,
      "birthMonth": null,
      "birthMonthKnown": false,
      "avatarColor": "plum",
      "tagKeys": ["adult"],
      "sortOrder": 2,
      "archivedAt": null,
      "createdAt": "2026-05-21T00:02:00Z",
      "updatedAt": "2026-05-21T00:02:00Z",
      "version": 1
    }
  ],
  "storageNodes": [
    {
      "id": "storage-bedroom",
      "householdId": "household-release",
      "parentId": null,
      "name": "Main Bedroom",
      "fullPath": "Main Bedroom",
      "pathDepth": 0,
      "sortOrder": 1,
      "directGarmentCount": 0,
      "subtreeGarmentCount": 1,
      "createdAt": "2026-05-21T00:03:00Z",
      "updatedAt": "2026-05-21T00:03:00Z",
      "version": 1
    },
    {
      "id": "storage-wardrobe",
      "householdId": "household-release",
      "parentId": "storage-bedroom",
      "name": "Wardrobe A",
      "fullPath": "Main Bedroom / Wardrobe A",
      "pathDepth": 1,
      "sortOrder": 1,
      "directGarmentCount": 1,
      "subtreeGarmentCount": 1,
      "createdAt": "2026-05-21T00:04:00Z",
      "updatedAt": "2026-05-21T00:04:00Z",
      "version": 1
    }
  ],
  "recentGarments": [
    {
      "id": "garment-rain-coat",
      "householdId": "household-release",
      "familyMemberId": "member-child",
      "storageNodeId": "storage-wardrobe",
      "name": "Release Rain Coat",
      "categoryKey": "outerwear",
      "seasonKeys": ["autumn", "winter"],
      "sizeNote": "120",
      "fitStatus": "TooSmall",
      "currentState": "ToWash",
      "ownerDisplayName": "Child",
      "storageFullPath": "Main Bedroom / Wardrobe A",
      "images": [
        {
          "id": "image-rain-coat",
          "householdId": "household-release",
          "garmentId": "garment-rain-coat",
          "objectKey": "fixtures/release/rain-coat-original.jpg",
          "thumbnailSmallKey": "fixtures/release/rain-coat-small.jpg",
          "thumbnailMediumKey": "fixtures/release/rain-coat-medium.jpg",
          "contentType": "image/jpeg",
          "width": 800,
          "height": 1000,
          "sortOrder": 0,
          "isPrimary": true,
          "lifecycleState": "Active",
          "createdAt": "2026-05-21T00:05:00Z",
          "updatedAt": "2026-05-21T00:05:00Z",
          "version": 1
        }
      ],
      "createdAt": "2026-05-21T00:06:00Z",
      "updatedAt": "2026-05-21T00:07:00Z",
      "version": 2
    }
  ],
  "permissions": {
    "canManageHousehold": true,
    "canManageInvites": true,
    "canManageMembers": true,
    "canManageStorage": true,
    "canManageGarments": true,
    "canManageGarmentState": true
  },
  "serverTime": "2026-05-21T00:08:00Z",
  "serverVersion": 42
}
""".data(using: .utf8)!

private let releaseSearchJSON = """
{
  "garments": [
    {
      "id": "garment-rain-coat",
      "householdId": "household-release",
      "familyMemberId": "member-child",
      "storageNodeId": "storage-wardrobe",
      "name": "Release Rain Coat",
      "categoryKey": "outerwear",
      "seasonKeys": ["autumn", "winter"],
      "sizeNote": "120",
      "fitStatus": "TooSmall",
      "currentState": "ToWash",
      "ownerDisplayName": "Child",
      "storageFullPath": "Main Bedroom / Wardrobe A",
      "images": [
        {
          "id": "image-rain-coat",
          "householdId": "household-release",
          "garmentId": "garment-rain-coat",
          "objectKey": "fixtures/release/rain-coat-original.jpg",
          "thumbnailSmallKey": "fixtures/release/rain-coat-small.jpg",
          "thumbnailMediumKey": "fixtures/release/rain-coat-medium.jpg",
          "contentType": "image/jpeg",
          "width": 800,
          "height": 1000,
          "sortOrder": 0,
          "isPrimary": true,
          "lifecycleState": "Active",
          "createdAt": "2026-05-21T00:05:00Z",
          "updatedAt": "2026-05-21T00:05:00Z",
          "version": 1
        }
      ],
      "createdAt": "2026-05-21T00:06:00Z",
      "updatedAt": "2026-05-21T00:07:00Z",
      "version": 2
    }
  ],
  "total": 1
}
""".data(using: .utf8)!

private let releaseStateTransitionJSON = """
{
  "garment": {
    "id": "garment-rain-coat",
    "householdId": "household-release",
    "familyMemberId": "member-child",
    "storageNodeId": "storage-wardrobe",
    "name": "Release Rain Coat",
    "categoryKey": "outerwear",
    "seasonKeys": ["autumn", "winter"],
    "sizeNote": "120",
    "fitStatus": "TooSmall",
    "currentState": "DeclutterCandidate",
    "ownerDisplayName": "Child",
    "storageFullPath": "Main Bedroom / Wardrobe A",
    "images": [],
    "createdAt": "2026-05-21T00:06:00Z",
    "updatedAt": "2026-05-21T00:09:00Z",
    "version": 3
  },
  "recentHistory": [
    {
      "id": "history-declutter",
      "householdId": "household-release",
      "garmentId": "garment-rain-coat",
      "previousState": "ToWash",
      "newState": "DeclutterCandidate",
      "actorUserId": "user-release-parent",
      "actorDisplayName": "Release Parent",
      "note": "整理确认",
      "changedAt": "2026-05-21T00:09:00Z"
    },
    {
      "id": "history-wash",
      "householdId": "household-release",
      "garmentId": "garment-rain-coat",
      "previousState": "InCloset",
      "newState": "ToWash",
      "actorUserId": "user-release-parent",
      "actorDisplayName": "Release Parent",
      "note": null,
      "changedAt": "2026-05-21T00:07:00Z"
    }
  ],
  "total": 2,
  "hasMore": false
}
""".data(using: .utf8)!

private let releaseReviewJSON = """
{
  "items": [
    {
      "id": "garment-rain-coat",
      "householdId": "household-release",
      "familyMemberId": "member-child",
      "storageNodeId": "storage-wardrobe",
      "name": "Release Rain Coat",
      "categoryKey": "outerwear",
      "seasonKeys": ["autumn", "winter"],
      "sizeNote": "120",
      "fitStatus": "TooSmall",
      "currentState": "DeclutterCandidate",
      "ownerDisplayName": "Child",
      "storageFullPath": "Main Bedroom / Wardrobe A",
      "images": [],
      "createdAt": "2026-05-21T00:06:00Z",
      "updatedAt": "2026-05-21T00:09:00Z",
      "version": 3,
      "pendingReasons": [
        { "key": "declutter_candidate", "label": "断舍离", "severity": 1 },
        { "key": "too_small", "label": "偏小", "severity": 2 }
      ]
    }
  ],
  "total": 1,
  "limit": 25,
  "offset": 0,
  "hasMore": false
}
""".data(using: .utf8)!
