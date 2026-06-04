import Foundation

struct HealthStatus: Decodable, Equatable {
    let status: String
    let service: String
    let timestamp: Date
    let requestId: String
    let database: String?
}

struct APIClient {
    var baseURL: URL
    var session: URLSession

    init(
        baseURL: URL = URL(string: "http://127.0.0.1:3000")!,
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.session = session
    }

    func health() async throws -> HealthStatus {
        let url = baseURL.appending(path: "/v1/health")
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(HealthStatus.self, from: data)
    }

    func signInWithApple(
        identityToken: String,
        authorizationCode: String?,
        displayName: String?,
        email: String?
    ) async throws -> AuthSessionResponse {
        let body = AppleSignInRequest(
            identityToken: identityToken,
            authorizationCode: authorizationCode,
            displayName: displayName,
            email: email,
            deviceLabel: "iOS"
        )
        return try await post("/v1/auth/apple", body: body)
    }

    func refreshSession(refreshToken: String) async throws -> AuthSessionResponse {
        try await post("/v1/auth/refresh", body: RefreshSessionRequest(refreshToken: refreshToken, deviceLabel: "iOS"))
    }

    func signOut(refreshToken: String, accessToken: String) async throws {
        _ = try await postNoContent(
            "/v1/auth/sign-out",
            body: SignOutRequest(refreshToken: refreshToken),
            accessToken: accessToken
        )
    }

    func createHousehold(name: String, accessToken: String) async throws -> HouseholdBootstrap {
        try await post("/v1/households", body: CreateHouseholdRequest(name: name), accessToken: accessToken)
    }

    func joinHousehold(code: String, accessToken: String) async throws -> HouseholdBootstrap {
        try await post("/v1/households/join", body: JoinHouseholdRequest(code: code), accessToken: accessToken)
    }

    func listFamilyMembers(accessToken: String) async throws -> [FamilyMember] {
        try await get("/v1/family-members", accessToken: accessToken)
    }

    func createFamilyMember(_ request: SaveFamilyMemberRequest, accessToken: String) async throws -> FamilyMember {
        try await post("/v1/family-members", body: request, accessToken: accessToken)
    }

    func updateFamilyMember(
        id: String,
        request: SaveFamilyMemberRequest,
        accessToken: String
    ) async throws -> FamilyMember {
        try await patch("/v1/family-members/\(id)", body: request, accessToken: accessToken)
    }

    func archiveFamilyMember(id: String, accessToken: String) async throws -> FamilyMember {
        try await post("/v1/family-members/\(id)/archive", body: EmptyRequest(), accessToken: accessToken)
    }

    func bootstrap(accessToken: String) async throws -> HouseholdBootstrap {
        try await get("/v1/sync/bootstrap", accessToken: accessToken)
    }

    func listStorageNodes(accessToken: String) async throws -> [StorageNode] {
        try await get("/v1/storage-nodes", accessToken: accessToken)
    }

    func createStorageNode(_ request: CreateStorageNodeRequest, accessToken: String) async throws -> StorageNode {
        try await post("/v1/storage-nodes", body: request, accessToken: accessToken)
    }

    func updateStorageNode(
        id: String,
        request: UpdateStorageNodeRequest,
        accessToken: String
    ) async throws -> StorageNode {
        try await patch("/v1/storage-nodes/\(id)", body: request, accessToken: accessToken)
    }

    func moveStorageNode(
        id: String,
        request: MoveStorageNodeRequest,
        accessToken: String
    ) async throws -> StorageNode {
        try await post("/v1/storage-nodes/\(id)/commands/move", body: request, accessToken: accessToken)
    }

    func archiveStorageNode(id: String, accessToken: String) async throws -> StorageNode {
        try await post("/v1/storage-nodes/\(id)/archive", body: EmptyRequest(), accessToken: accessToken)
    }

    func listStorageNodeGarments(id: String, accessToken: String) async throws -> StorageNodeDirectGarmentsResponse {
        try await get("/v1/storage-nodes/\(id)/garments", accessToken: accessToken)
    }

    func listRecentGarments(accessToken: String) async throws -> GarmentRecentListResponse {
        try await get("/v1/garments/recent", accessToken: accessToken)
    }

    func searchGarments(query: GarmentSearchQuery, accessToken: String) async throws -> GarmentSearchResponse {
        try await get(searchGarmentsURL(query: query), accessToken: accessToken)
    }

    func searchGarmentsURL(query: GarmentSearchQuery) -> URL {
        var components = URLComponents(url: baseURL.appending(path: "/v1/search/garments"), resolvingAgainstBaseURL: false)!
        var queryItems: [URLQueryItem] = []

        let keyword = query.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !keyword.isEmpty {
            queryItems.append(URLQueryItem(name: "q", value: keyword))
        }
        if let ownerId = query.ownerId {
            queryItems.append(URLQueryItem(name: "ownerId", value: ownerId))
        }
        if let categoryKey = query.categoryKey {
            queryItems.append(URLQueryItem(name: "categoryKey", value: categoryKey))
        }
        for seasonKey in query.seasonKeys.sorted() {
            queryItems.append(URLQueryItem(name: "seasonKeys", value: seasonKey))
        }
        if let state = query.state {
            queryItems.append(URLQueryItem(name: "state", value: state.rawValue))
        }
        if let fitStatus = query.fitStatus {
            queryItems.append(URLQueryItem(name: "fitStatus", value: fitStatus.rawValue))
        }
        if let storageNodeId = query.storageNodeId {
            queryItems.append(URLQueryItem(name: "storageNodeId", value: storageNodeId))
        }
        queryItems.append(URLQueryItem(name: "limit", value: String(query.limit)))

        components.queryItems = queryItems
        return components.url!
    }

    func listReviewMembers(accessToken: String) async throws -> ReviewMemberSummaryResponse {
        try await get("/v1/review/members", accessToken: accessToken)
    }

    func listReviewGarments(
        memberId: String,
        query: ReviewGarmentQuery,
        accessToken: String
    ) async throws -> ReviewGarmentListResponse {
        try await get(reviewGarmentsURL(memberId: memberId, query: query), accessToken: accessToken)
    }

    func reviewGarmentsURL(memberId: String, query: ReviewGarmentQuery) -> URL {
        var components = URLComponents(url: baseURL.appending(path: "/v1/review/members/\(memberId)/garments"), resolvingAgainstBaseURL: false)!
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "mode", value: query.mode.rawValue)
        ]

        for seasonKey in query.seasonKeys.sorted() {
            queryItems.append(URLQueryItem(name: "seasonKeys", value: seasonKey))
        }
        if let fitStatus = query.fitStatus {
            queryItems.append(URLQueryItem(name: "fitStatus", value: fitStatus.rawValue))
        }
        if let categoryKey = query.categoryKey {
            queryItems.append(URLQueryItem(name: "categoryKey", value: categoryKey))
        }
        if let storageNodeId = query.storageNodeId {
            queryItems.append(URLQueryItem(name: "storageNodeId", value: storageNodeId))
        }
        queryItems.append(URLQueryItem(name: "limit", value: String(query.limit)))
        queryItems.append(URLQueryItem(name: "offset", value: String(query.offset)))

        components.queryItems = queryItems
        return components.url!
    }

    func getGarment(id: String, accessToken: String) async throws -> Garment {
        try await get("/v1/garments/\(id)", accessToken: accessToken)
    }

    func createGarment(_ request: SaveGarmentRequest, accessToken: String) async throws -> Garment {
        try await post("/v1/garments", body: request, accessToken: accessToken)
    }

    func updateGarment(id: String, request: SaveGarmentRequest, accessToken: String) async throws -> Garment {
        try await patch("/v1/garments/\(id)", body: request, accessToken: accessToken)
    }

    func archiveGarment(id: String, accessToken: String) async throws -> Garment {
        try await post("/v1/garments/\(id)/archive", body: EmptyRequest(), accessToken: accessToken)
    }

    func transitionGarmentState(
        garmentId: String,
        newState: GarmentLifecycleState,
        note: String?,
        accessToken: String
    ) async throws -> GarmentStateTransitionResponse {
        try await post(
            "/v1/garments/\(garmentId)/commands/state-transition",
            body: GarmentStateTransitionRequest(newState: newState, note: note),
            accessToken: accessToken
        )
    }

    func listGarmentStateHistory(
        garmentId: String,
        limit: Int = 50,
        offset: Int = 0,
        accessToken: String
    ) async throws -> GarmentStateHistoryResponse {
        try await get(garmentStateHistoryURL(garmentId: garmentId, limit: limit, offset: offset), accessToken: accessToken)
    }

    func garmentStateHistoryURL(garmentId: String, limit: Int = 50, offset: Int = 0) -> URL {
        var components = URLComponents(
            url: baseURL.appending(path: "/v1/garments/\(garmentId)/state-history"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset))
        ]
        return components.url!
    }

    func listGarmentImages(garmentId: String, accessToken: String) async throws -> GarmentImagesResponse {
        try await get("/v1/garments/\(garmentId)/images", accessToken: accessToken)
    }

    func garmentImageContentURL(id: String) -> URL {
        baseURL.appending(path: "/v1/images/\(id)/content")
    }

    func garmentImageContent(id: String, accessToken: String) async throws -> Data {
        var request = URLRequest(url: garmentImageContentURL(id: id))
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }
        return data
    }

    func uploadImageData(to uploadURL: URL, contentType: String, data: Data) async throws {
        var request = URLRequest(url: uploadURL)
        request.httpMethod = "PUT"
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = data

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }
    }

    func downloadImageData(from readURL: URL) async throws -> Data {
        var request = URLRequest(url: readURL)
        request.httpMethod = "GET"

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }
        return data
    }

    func uploadGarmentImage(
        garmentId: String,
        data: Data,
        fileName: String,
        mimeType: String,
        accessToken: String
    ) async throws -> GarmentImage {
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: baseURL.appending(path: "/v1/garments/\(garmentId)/images"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = multipartBody(
            boundary: boundary,
            fieldName: "file",
            fileName: fileName,
            mimeType: mimeType,
            data: data
        )

        let (responseData, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(GarmentImage.self, from: responseData)
    }

    func createImageUploadIntent(
        garmentId: String,
        contentType: String,
        sizeBytes: Int,
        accessToken: String
    ) async throws -> ImageUploadIntentResponse {
        try await post(
            "/v1/garments/\(garmentId)/images/upload-intents",
            body: CreateImageUploadIntentRequest(contentType: contentType, sizeBytes: sizeBytes),
            accessToken: accessToken
        )
    }

    func confirmImageUpload(id: String, accessToken: String) async throws -> GarmentImage {
        try await post("/v1/images/\(id)/confirm-upload", body: EmptyRequest(), accessToken: accessToken)
    }

    func createImageReadAccess(id: String, accessToken: String) async throws -> ImageReadAccessResponse {
        try await post("/v1/images/\(id)/read-access", body: EmptyRequest(), accessToken: accessToken)
    }

    func archiveGarmentImage(id: String, accessToken: String) async throws -> GarmentImage {
        try await post("/v1/images/\(id)/archive", body: EmptyRequest(), accessToken: accessToken)
    }

    func setPrimaryGarmentImage(id: String, accessToken: String) async throws -> GarmentImage {
        try await post("/v1/images/\(id)/primary", body: EmptyRequest(), accessToken: accessToken)
    }

    private func get<ResponseBody: Decodable>(_ path: String, accessToken: String? = nil) async throws -> ResponseBody {
        try await get(baseURL.appending(path: path), accessToken: accessToken)
    }

    private func get<ResponseBody: Decodable>(_ url: URL, accessToken: String? = nil) async throws -> ResponseBody {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ResponseBody.self, from: data)
    }

    private func patch<RequestBody: Encodable, ResponseBody: Decodable>(
        _ path: String,
        body: RequestBody,
        accessToken: String? = nil
    ) async throws -> ResponseBody {
        let (data, response) = try await session.data(for: request(path, method: "PATCH", body: body, accessToken: accessToken))

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ResponseBody.self, from: data)
    }

    private func post<RequestBody: Encodable, ResponseBody: Decodable>(
        _ path: String,
        body: RequestBody,
        accessToken: String? = nil
    ) async throws -> ResponseBody {
        let (data, response) = try await session.data(for: request(path, method: "POST", body: body, accessToken: accessToken))

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.responseFailed(
                statusCode: (response as? HTTPURLResponse)?.statusCode,
                body: String(data: data, encoding: .utf8)
            )
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ResponseBody.self, from: data)
    }

    private func postNoContent<RequestBody: Encodable>(
        _ path: String,
        body: RequestBody,
        accessToken: String? = nil
    ) async throws {
        let (_, response) = try await session.data(for: request(path, method: "POST", body: body, accessToken: accessToken))

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw APIClientError.unhealthyResponse
        }
    }

    private func request<RequestBody: Encodable>(
        _ path: String,
        method: String,
        body: RequestBody,
        accessToken: String?
    ) throws -> URLRequest {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    private func multipartBody(
        boundary: String,
        fieldName: String,
        fileName: String,
        mimeType: String,
        data: Data
    ) -> Data {
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(fieldName)\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        return body
    }
}

private struct EmptyRequest: Encodable {}

enum APIClientError: Error, Equatable {
    case unhealthyResponse
    case responseFailed(statusCode: Int?, body: String?)
}

extension APIClientError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .unhealthyResponse:
            return "The server returned an unsuccessful response."
        case let .responseFailed(statusCode, body):
            let status = statusCode.map { "HTTP \($0)" } ?? "No HTTP status"
            let bodyText = body.flatMap { $0.isEmpty ? nil : $0 } ?? "No response body"
            return "\(status): \(bodyText)"
        }
    }
}

extension APIClient {
    static let preview = APIClient()
}
