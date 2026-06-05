import XCTest
import SwiftUI
import UIKit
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

    func testRemotePhotoTemporaryPUTUsesContentTypeAndNoBearerAuthorization() async throws {
        var observedRequest: URLRequest?
        let client = makeAPIClient { request in
            observedRequest = request
            return self.httpResponse(for: request, statusCode: 200, body: Data())
        }
        let uploadURL = URL(string: "http://localhost:3000/temporary-upload")!
        let payload = Data([0x01, 0x02, 0x03])

        try await client.uploadImageData(to: uploadURL, contentType: "image/jpeg", data: payload)

        XCTAssertEqual(observedRequest?.httpMethod, "PUT")
        XCTAssertEqual(observedRequest?.url?.path, "/temporary-upload")
        XCTAssertEqual(observedRequest?.value(forHTTPHeaderField: "Content-Type"), "image/jpeg")
        XCTAssertNil(observedRequest?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(requestBodyData(observedRequest), payload)
    }

    func testRemoteImageServiceRefreshesReadAccessOnceAfterDownloadFailure() async throws {
        var readAccessCount = 0
        var requestedPaths: [String] = []
        let client = makeAPIClient { request in
            let path = request.url?.path ?? ""
            requestedPaths.append(path)

            if path == "/v1/images/image-rain-coat/read-access" {
                readAccessCount += 1
                let body = Data("""
                {
                  "imageId": "image-rain-coat",
                  "url": "http://localhost:3000/temporary-read-\(readAccessCount)",
                  "expiresAt": "2099-06-03T15:00:00Z",
                  "contentType": "image/jpeg"
                }
                """.utf8)
                return self.httpResponse(for: request, statusCode: 201, body: body)
            }

            if path == "/temporary-read-1" {
                return self.httpResponse(for: request, statusCode: 403, body: Data())
            }

            if path == "/temporary-read-2" {
                return self.httpResponse(for: request, statusCode: 200, body: Data([0x89, 0x50]))
            }

            return self.httpResponse(for: request, statusCode: 404, body: Data())
        }
        let service = RemoteImageService(refreshLeadTime: 0)

        let data = try await service.imageData(for: releaseGarmentFixture.images![0], accessToken: "access-token", apiClient: client)

        XCTAssertEqual(data, Data([0x89, 0x50]))
        XCTAssertEqual(readAccessCount, 2)
        XCTAssertEqual(requestedPaths, [
            "/v1/images/image-rain-coat/read-access",
            "/temporary-read-1",
            "/v1/images/image-rain-coat/read-access",
            "/temporary-read-2"
        ])
    }

    func testRemotePhotoUploadServiceCallsIntentPUTAndConfirmInOrder() async throws {
        var requestedPaths: [String] = []
        let client = makeAPIClient { request in
            let path = request.url?.path ?? ""
            requestedPaths.append(path)

            if path == "/v1/garments/garment-rain-coat/images/upload-intents" {
                let body = Data("""
                {
                  "imageId": "image-rain-coat",
                  "uploadUrl": "http://localhost:3000/temporary-upload",
                  "uploadExpiresAt": "2099-06-03T15:00:00Z",
                  "method": "PUT",
                  "contentType": "image/jpeg",
                  "sizeBytes": 1234
                }
                """.utf8)
                return self.httpResponse(for: request, statusCode: 201, body: body)
            }

            if path == "/temporary-upload" {
                XCTAssertEqual(request.httpMethod, "PUT")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "image/jpeg")
                XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
                return self.httpResponse(for: request, statusCode: 200, body: Data())
            }

            if path == "/v1/images/image-rain-coat/confirm-upload" {
                return self.httpResponse(for: request, statusCode: 201, body: self.releaseGarmentImageJSON)
            }

            return self.httpResponse(for: request, statusCode: 404, body: Data())
        }
        let service = GarmentImageUploadService()

        let image = try await service.upload(
            sourceData: makeJPEGData(),
            garmentId: "garment-rain-coat",
            accessToken: "access-token",
            apiClient: client
        )

        XCTAssertEqual(image.id, "image-rain-coat")
        XCTAssertEqual(requestedPaths, [
            "/v1/garments/garment-rain-coat/images/upload-intents",
            "/temporary-upload",
            "/v1/images/image-rain-coat/confirm-upload"
        ])
    }

    func testGarmentPhotoStripUsesRemoteReadAccessLoaderWithoutExposingStorageKeys() throws {
        let apiSource = try sourceFileContents("ios/EClosetApp/Data/APIClient.swift")
        let stripSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentPhotoStripView.swift")
        let detailSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentDetailView.swift")

        XCTAssertTrue(apiSource.contains("func createImageReadAccess(id: String, accessToken: String) async throws -> ImageReadAccessResponse"))
        XCTAssertTrue(apiSource.contains("func downloadImageData(from readURL: URL) async throws -> Data"))
        XCTAssertTrue(apiSource.contains("Authorization"))
        XCTAssertTrue(stripSource.contains("Image(uiImage: uiImage)"))
        XCTAssertTrue(stripSource.contains("照片加载失败"))
        XCTAssertTrue(stripSource.contains("frame(width: 160, height: 180)"))
        XCTAssertTrue(stripSource.contains("imageLoader(image)"))
        XCTAssertTrue(stripSource.contains("设为主图"))
        XCTAssertFalse(stripSource.contains("Image(systemName: image.isPrimary ? \"star.fill\" : \"photo\")"))
        XCTAssertFalse(stripSource.contains("objectKey"))
        XCTAssertFalse(stripSource.contains("thumbnailSmallKey"))
        XCTAssertTrue(detailSource.contains("imageLoader: loadImageContent"))
        XCTAssertTrue(detailSource.contains("remoteImageService.imageData(for: image, accessToken: accessToken, apiClient: apiClient)"))
        XCTAssertTrue(detailSource.contains("imageUploadService.upload("))
        XCTAssertTrue(detailSource.contains("apiClient.setPrimaryGarmentImage"))
        XCTAssertTrue(detailSource.contains("照片暂时无法上传，请稍后重试。"))
        XCTAssertTrue(detailSource.contains("照片暂时无法移除，请稍后重试。"))
        XCTAssertFalse(detailSource.contains("apiClient.garmentImageContent(id: image.id, accessToken: accessToken)"))
        XCTAssertFalse(detailSource.contains("apiClient.uploadGarmentImage("))
    }

    func testCreateDraftPhotosAndListThumbnailsUseDetailUploadAndReadAccess() throws {
        let formSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentFormView.swift")
        let searchSource = try sourceFileContents("ios/EClosetApp/Features/Search/InventorySearchView.swift")
        let recentSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentsRecentListView.swift")
        let storageSource = try sourceFileContents("ios/EClosetApp/Features/Storage/StorageRootView.swift")
        let reviewSource = try sourceFileContents("ios/EClosetApp/Features/Review/ReviewMemberDetailView.swift")
        let thumbnailSource = try sourceFileContents("ios/EClosetApp/Features/Shared/RemoteGarmentThumbnailView.swift")
        let searchRowSource = try sourceFileContents("ios/EClosetApp/Features/Search/GarmentSearchResultRow.swift")

        XCTAssertTrue(formSource.contains("GarmentPhotoDraft"))
        XCTAssertTrue(formSource.contains("draftPhotos"))
        XCTAssertTrue(formSource.contains("onSavedWithPhotos"))
        XCTAssertTrue(formSource.contains("appendDraftPhoto"))
        XCTAssertFalse(formSource.contains("createImageUploadIntent"))
        XCTAssertFalse(formSource.contains("confirmImageUpload"))

        for source in [searchSource, recentSource, storageSource, reviewSource] {
            XCTAssertTrue(source.contains("pendingDetailUploadPhotos"))
            XCTAssertTrue(source.contains("onSavedWithPhotos"))
            XCTAssertTrue(source.contains("initialUploadPhotos"))
        }

        XCTAssertTrue(thumbnailSource.contains("RemoteGarmentThumbnailView"))
        XCTAssertTrue(thumbnailSource.contains("remoteImageService.imageData"))
        XCTAssertTrue(thumbnailSource.contains("lifecycleState == .active"))
        XCTAssertTrue(searchRowSource.contains("RemoteGarmentThumbnailView"))
        XCTAssertTrue(reviewSource.contains("RemoteGarmentThumbnailView"))

        for source in [formSource, searchSource, recentSource, storageSource, reviewSource, thumbnailSource, searchRowSource] {
            XCTAssertFalse(source.contains("objectKey"))
            XCTAssertFalse(source.contains("thumbnailSmallKey"))
            XCTAssertFalse(source.contains("thumbnailMediumKey"))
        }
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

    func testPhase13LoginScreenKeepsFirstUseAppleFirstAndDebugOnly() throws {
        let source = try sourceFileContents("ios/EClosetApp/Features/Auth/SignInView.swift")

        XCTAssertTrue(source.contains("IClosetLoginBackground"))
        XCTAssertTrue(source.contains("IClosetWardrobeMark"))
        XCTAssertTrue(source.contains("Text(\"iCloset\")"))
        XCTAssertTrue(source.contains("Text(\"家庭衣橱 · 井井有条\")"))
        XCTAssertTrue(source.contains("SignInWithAppleButton(.signIn)"))
        XCTAssertTrue(source.contains(".accessibilityLabel(\"使用 Apple 登录\")"))
        XCTAssertFalse(source.contains("家庭衣物总览"))
        XCTAssertFalse(source.contains("待清洗"))
        XCTAssertFalse(source.contains("待收纳"))
        XCTAssertFalse(source.contains("近7天新增"))

        assertTextIsDebugOnly("IClosetButton(\"本地调试登录\"", in: source)
        assertTextIsDebugOnly("private func debugSignIn() async", in: source)
    }

    func testPhase13LiquidGlassStaysBehindSharedFunctionalSurfaces() throws {
        let componentSource = try sourceFileContents("ios/EClosetApp/DesignSystem/IClosetComponents.swift")

        XCTAssertTrue(componentSource.contains("IClosetNativeGlassModifier"))
        XCTAssertTrue(componentSource.contains("#available(iOS 26.0, *)"))
        XCTAssertTrue(componentSource.contains(".glassEffect(.regular.interactive()"))
        XCTAssertTrue(componentSource.contains(".glassEffect(.regular.tint(IClosetTheme.ColorToken.accentPrimary).interactive()"))

        let featurePaths = [
            "ios/EClosetApp/Features/Auth/SignInView.swift",
            "ios/EClosetApp/Features/Garments/GarmentDetailView.swift",
            "ios/EClosetApp/Features/Garments/GarmentPhotoStripView.swift",
            "ios/EClosetApp/Features/Search/GarmentSearchResultRow.swift",
            "ios/EClosetApp/Features/Search/InventorySearchView.swift",
            "ios/EClosetApp/Features/Storage/StorageRootView.swift",
            "ios/EClosetApp/Features/Review/ReviewMemberDetailView.swift"
        ]

        for path in featurePaths {
            let source = try sourceFileContents(path)
            XCTAssertFalse(source.contains(".glassEffect("), "\(path) should use shared iCloset glass components.")
        }
    }

    func testPhase13RemotePhotoFailuresStayRecoverableAndGeneric() throws {
        let stripSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentPhotoStripView.swift")
        let detailSource = try sourceFileContents("ios/EClosetApp/Features/Garments/GarmentDetailView.swift")
        let thumbnailSource = try sourceFileContents("ios/EClosetApp/Features/Shared/RemoteGarmentThumbnailView.swift")
        let searchRowSource = try sourceFileContents("ios/EClosetApp/Features/Search/GarmentSearchResultRow.swift")
        let reviewSource = try sourceFileContents("ios/EClosetApp/Features/Review/ReviewMemberDetailView.swift")

        XCTAssertTrue(stripSource.contains("Text(\"待添加照片\")"))
        XCTAssertTrue(stripSource.contains("Text(\"照片加载失败\")"))
        XCTAssertTrue(stripSource.contains("Text(\"照片上传失败\")"))
        XCTAssertTrue(stripSource.contains("Button(\"重试\")"))
        XCTAssertTrue(stripSource.contains("Button(\"移除\", role: .destructive)"))
        XCTAssertTrue(detailSource.contains("apiClient.setPrimaryGarmentImage"))
        XCTAssertTrue(detailSource.contains("照片暂时无法上传，请稍后重试。"))
        XCTAssertTrue(detailSource.contains("照片暂时无法移除，请稍后重试。"))
        XCTAssertTrue(thumbnailSource.contains("lifecycleState == .active"))
        XCTAssertTrue(searchRowSource.contains("RemoteGarmentThumbnailView"))
        XCTAssertTrue(reviewSource.contains("RemoteGarmentThumbnailView"))

        for source in [stripSource, detailSource, thumbnailSource, searchRowSource, reviewSource] {
            XCTAssertFalse(source.contains("MinIO"))
            XCTAssertFalse(source.contains("X-Amz-Signature"))
            XCTAssertFalse(source.contains("AWSAccessKeyId"))
            XCTAssertFalse(source.contains("URL 过期"))
            XCTAssertFalse(source.contains("确认失败"))
            XCTAssertFalse(source.contains("预签名"))
        }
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

    private func assertTextIsDebugOnly(_ needle: String, in source: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let needleRange = source.range(of: needle) else {
            XCTFail("Missing expected DEBUG-only source: \(needle)", file: file, line: line)
            return
        }

        let beforeNeedle = source.startIndex..<needleRange.lowerBound
        let afterNeedle = needleRange.upperBound..<source.endIndex
        XCTAssertNotNil(source.range(of: "#if DEBUG", range: beforeNeedle), "\(needle) should be inside #if DEBUG.", file: file, line: line)
        XCTAssertNotNil(source.range(of: "#endif", range: afterNeedle), "\(needle) should be closed by #endif.", file: file, line: line)
    }

    private func requestBodyData(_ request: URLRequest?) -> Data? {
        if let data = request?.httpBody {
            return data
        }
        guard let stream = request?.httpBodyStream else {
            return nil
        }

        stream.open()
        defer { stream.close() }

        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read > 0 {
                data.append(buffer, count: read)
            } else {
                break
            }
        }
        return data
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
                    sizeBytes: 1234,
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

    private var releaseGarmentImageJSON: Data {
        Data("""
        {
          "id": "image-rain-coat",
          "householdId": "household-release",
          "garmentId": "garment-rain-coat",
          "objectKey": "fixtures/release/rain-coat-original.jpg",
          "thumbnailSmallKey": "fixtures/release/rain-coat-small.jpg",
          "thumbnailMediumKey": "fixtures/release/rain-coat-medium.jpg",
          "contentType": "image/jpeg",
          "sizeBytes": 1234,
          "width": 800,
          "height": 1000,
          "sortOrder": 0,
          "isPrimary": true,
          "lifecycleState": "Active",
          "createdAt": "2026-05-21T00:00:00Z",
          "updatedAt": "2026-05-21T00:00:00Z",
          "version": 1
        }
        """.utf8)
    }

    private func makeJPEGData() -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        let image = renderer.image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return image.jpegData(compressionQuality: 0.9)!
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
          "sizeBytes": 1234,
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
          "sizeBytes": 1234,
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
