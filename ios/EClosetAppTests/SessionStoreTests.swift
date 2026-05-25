import XCTest
@testable import EClosetApp

@MainActor
final class SessionStoreTests: XCTestCase {
    override func tearDown() {
        URLProtocolStub.requestHandler = nil
        super.tearDown()
    }

    func testRestoreRefreshesSessionAndLoadsCachedBootstrap() async throws {
        let userDefaults = try makeUserDefaults()
        let cacheStore = HouseholdCacheStore(userDefaults: userDefaults)
        cacheStore.save(.phaseTwoCacheFixture)
        let keychain = InMemoryKeychain(initialToken: "old-refresh")
        let apiClient = makeAPIClient { request in
            XCTAssertEqual(request.url?.path, "/v1/auth/refresh")
            XCTAssertEqual(request.httpMethod, "POST")
            return jsonResponse(
                for: request,
                body: """
                {
                  "user": {
                    "id": "user-1",
                    "displayName": "Parent",
                    "email": "parent@example.test",
                    "createdAt": "2026-05-18T00:00:00Z",
                    "updatedAt": "2026-05-18T00:00:00Z"
                  },
                  "accessToken": "access-token",
                  "accessTokenExpiresAt": "2026-05-18T01:00:00Z",
                  "refreshToken": "new-refresh",
                  "refreshTokenExpiresAt": "2026-08-16T00:00:00Z",
                  "needsHouseholdOnboarding": false
                }
                """
            )
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: cacheStore)

        await store.restore()

        XCTAssertEqual(store.route, .householdReady)
        XCTAssertEqual(store.user?.id, "user-1")
        XCTAssertEqual(store.bearerToken(), "access-token")
        XCTAssertEqual(store.bootstrap?.household?.id, "household-cached")
        XCTAssertEqual(keychain.token, "new-refresh")
    }

    func testRestoreExpiresSessionAndClearsRefreshTokenWhenRefreshFails() async throws {
        let keychain = InMemoryKeychain(initialToken: "stale-refresh")
        let apiClient = makeAPIClient { request in
            HTTPURLResponse(
                url: request.url!,
                statusCode: 401,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ).map { ($0, Data(#"{"message":"Unauthorized"}"#.utf8)) }!
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: HouseholdCacheStore(userDefaults: try makeUserDefaults()))

        await store.restore()

        XCTAssertEqual(store.route, .expired)
        XCTAssertNil(store.bearerToken())
        XCTAssertNil(keychain.token)
    }

    func testCreateHouseholdReturnedBootstrapInstallsReadyPermissionsAndCache() async throws {
        let userDefaults = try makeUserDefaults()
        let cacheStore = HouseholdCacheStore(userDefaults: userDefaults)
        let keychain = InMemoryKeychain(initialToken: nil)
        var requestedPaths: [String] = []
        let apiClient = makeAPIClient { request in
            let path = try XCTUnwrap(request.url?.path)
            requestedPaths.append(path)
            switch path {
            case "/v1/auth/apple":
                return jsonResponse(for: request, body: onboardingSessionBody)
            case "/v1/households":
                XCTAssertEqual(request.httpMethod, "POST")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")
                return jsonResponse(
                    for: request,
                    body: householdBootstrapBody(
                        householdId: "household-created",
                        householdName: "Family Closet",
                        membershipId: "membership-created",
                        role: "Admin",
                        memberJson: "",
                        serverVersion: 11
                    )
                )
            default:
                XCTFail("Unexpected request path: \(path)")
                return serverErrorResponse(for: request)
            }
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: cacheStore)

        await store.signInWithApple(identityToken: "identity", authorizationCode: nil, displayName: "Parent", email: "parent@example.test")
        let accessToken = try XCTUnwrap(store.bearerToken())
        let bootstrap = try await apiClient.createHousehold(name: "Family Closet", accessToken: accessToken)
        store.updateBootstrap(bootstrap)

        XCTAssertEqual(store.route, .householdReady)
        XCTAssertEqual(store.bootstrap?.household?.id, "household-created")
        XCTAssertEqual(store.bootstrap?.household?.serverVersion, 11)
        XCTAssertEqual(store.bootstrap?.permissions?.canManageMembers, true)
        XCTAssertEqual(cacheStore.load()?.household?.id, "household-created")
        XCTAssertEqual(cacheStore.load()?.serverVersion, 11)
        XCTAssertEqual(requestedPaths, ["/v1/auth/apple", "/v1/households"])
        XCTAssertFalse(requestedPaths.contains("/v1/sync/bootstrap"))
    }

    func testJoinHouseholdReturnedBootstrapInstallsReadyPermissionsAndCache() async throws {
        let userDefaults = try makeUserDefaults()
        let cacheStore = HouseholdCacheStore(userDefaults: userDefaults)
        let keychain = InMemoryKeychain(initialToken: nil)
        var requestedPaths: [String] = []
        let apiClient = makeAPIClient { request in
            let path = try XCTUnwrap(request.url?.path)
            requestedPaths.append(path)
            switch path {
            case "/v1/auth/apple":
                return jsonResponse(for: request, body: onboardingSessionBody)
            case "/v1/households/join":
                XCTAssertEqual(request.httpMethod, "POST")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access-token")
                return jsonResponse(
                    for: request,
                    body: householdBootstrapBody(
                        householdId: "household-joined",
                        householdName: "Joined Home",
                        membershipId: "membership-joined",
                        role: "Admin",
                        memberJson: """
                        {
                          "id": "member-invited",
                          "householdId": "household-joined",
                          "displayName": "Invited Child",
                          "birthYear": 2020,
                          "birthMonth": 5,
                          "birthMonthKnown": true,
                          "avatarColor": "mint",
                          "tagKeys": ["child"],
                          "archivedAt": null
                        }
                        """,
                        serverVersion: 13
                    )
                )
            default:
                XCTFail("Unexpected request path: \(path)")
                return serverErrorResponse(for: request)
            }
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: cacheStore)

        await store.signInWithApple(identityToken: "identity", authorizationCode: nil, displayName: "Parent", email: "parent@example.test")
        let accessToken = try XCTUnwrap(store.bearerToken())
        let bootstrap = try await apiClient.joinHousehold(code: "INVITE-123", accessToken: accessToken)
        store.updateBootstrap(bootstrap)

        XCTAssertEqual(store.route, .householdReady)
        XCTAssertEqual(store.bootstrap?.household?.id, "household-joined")
        XCTAssertEqual(store.bootstrap?.familyMembers?.first?.id, "member-invited")
        XCTAssertEqual(store.bootstrap?.permissions?.canManageMembers, true)
        XCTAssertEqual(cacheStore.load()?.household?.id, "household-joined")
        XCTAssertEqual(cacheStore.load()?.serverVersion, 13)
        XCTAssertEqual(requestedPaths, ["/v1/auth/apple", "/v1/households/join"])
        XCTAssertFalse(requestedPaths.contains("/v1/sync/bootstrap"))
    }

    func testCreateAndJoinFailuresDoNotMutateBootstrapOrCache() async throws {
        try await assertFailedHouseholdRequestDoesNotMutateSession(
            expectedPath: "/v1/households",
            performRequest: { apiClient, token in
                _ = try await apiClient.createHousehold(name: "Family Closet", accessToken: token)
            }
        )
        try await assertFailedHouseholdRequestDoesNotMutateSession(
            expectedPath: "/v1/households/join",
            performRequest: { apiClient, token in
                _ = try await apiClient.joinHousehold(code: "EXPIRED", accessToken: token)
            }
        )
    }

    func testHouseholdOnboardingViewsInstallReturnedBootstrapInsteadOfReadyBypass() throws {
        let createSource = try sourceFileContents("ios/EClosetApp/Features/Household/CreateHouseholdView.swift")
        XCTAssertTrue(createSource.contains("let bootstrap = try await apiClient.createHousehold"))
        XCTAssertTrue(createSource.contains("sessionStore.updateBootstrap(bootstrap)"))
        XCTAssertFalse(createSource.contains("markHouseholdReady()"))

        let joinSource = try sourceFileContents("ios/EClosetApp/Features/Household/JoinHouseholdView.swift")
        XCTAssertTrue(joinSource.contains("let bootstrap = try await apiClient.joinHousehold"))
        XCTAssertTrue(joinSource.contains("sessionStore.updateBootstrap(bootstrap)"))
        XCTAssertFalse(joinSource.contains("markHouseholdReady()"))
    }

    func testHouseholdReadyViewDoesNotAutoRefreshWhenBootstrapAlreadyExists() throws {
        let readySource = try sourceFileContents("ios/EClosetApp/Features/Household/HouseholdReadyView.swift")
        XCTAssertTrue(readySource.contains(".task {\n            await refreshIfNeeded()\n        }"))
        XCTAssertTrue(readySource.contains("private func refreshIfNeeded() async {\n        guard sessionStore.bootstrap == nil else { return }\n        await refresh()\n    }"))
        XCTAssertTrue(readySource.contains("Button(\"Refresh\") {\n                    Task { await refresh() }\n                }"))
    }

    func testSignInViewExposesDebugOnlyLocalSignIn() throws {
        let signInSource = try sourceFileContents("ios/EClosetApp/Features/Auth/SignInView.swift")

        XCTAssertTrue(signInSource.contains("#if DEBUG"))
        XCTAssertTrue(signInSource.contains("Button(\"Local Debug Sign In\")"))
        XCTAssertTrue(signInSource.contains("test-apple-sub:local-debug-user"))
        XCTAssertTrue(signInSource.contains("#endif"))
    }

    private func assertFailedHouseholdRequestDoesNotMutateSession(
        expectedPath: String,
        performRequest: @escaping (APIClient, String) async throws -> Void
    ) async throws {
        let userDefaults = try makeUserDefaults()
        let cacheStore = HouseholdCacheStore(userDefaults: userDefaults)
        let keychain = InMemoryKeychain(initialToken: nil)
        var requestedPaths: [String] = []
        let apiClient = makeAPIClient { request in
            let path = try XCTUnwrap(request.url?.path)
            requestedPaths.append(path)
            switch path {
            case "/v1/auth/apple":
                return jsonResponse(for: request, body: onboardingSessionBody)
            case expectedPath:
                return serverErrorResponse(for: request)
            default:
                XCTFail("Unexpected request path: \(path)")
                return serverErrorResponse(for: request)
            }
        }
        let store = SessionStore(apiClient: apiClient, keychain: keychain.client, cacheStore: cacheStore)

        await store.signInWithApple(identityToken: "identity", authorizationCode: nil, displayName: "Parent", email: "parent@example.test")
        let accessToken = try XCTUnwrap(store.bearerToken())

        do {
            try await performRequest(apiClient, accessToken)
            XCTFail("Expected household request failure for \(expectedPath)")
        } catch {
            XCTAssertEqual(store.route, .needsHouseholdOnboarding)
            XCTAssertNil(store.bootstrap)
            XCTAssertNil(cacheStore.load())
        }

        XCTAssertEqual(requestedPaths, ["/v1/auth/apple", expectedPath])
        XCTAssertFalse(requestedPaths.contains("/v1/sync/bootstrap"))
    }
}

private final class InMemoryKeychain {
    var token: String?

    init(initialToken: String?) {
        token = initialToken
    }

    var client: KeychainClient {
        KeychainClient(
            readRefreshToken: { self.token },
            saveRefreshToken: { self.token = $0 },
            deleteRefreshToken: { self.token = nil }
        )
    }
}

private func makeAPIClient(
    handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)
) -> APIClient {
    URLProtocolStub.requestHandler = handler
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [URLProtocolStub.self]
    return APIClient(
        baseURL: URL(string: "https://ecloset.test")!,
        session: URLSession(configuration: configuration)
    )
}

private func jsonResponse(for request: URLRequest, body: String) -> (HTTPURLResponse, Data) {
    let response = HTTPURLResponse(
        url: request.url!,
        statusCode: 200,
        httpVersion: nil,
        headerFields: ["Content-Type": "application/json"]
    )!
    return (response, Data(body.utf8))
}

private func serverErrorResponse(for request: URLRequest) -> (HTTPURLResponse, Data) {
    let response = HTTPURLResponse(
        url: request.url!,
        statusCode: 500,
        httpVersion: nil,
        headerFields: ["Content-Type": "application/json"]
    )!
    return (response, Data(#"{"message":"Request failed"}"#.utf8))
}

private func makeUserDefaults() throws -> UserDefaults {
    let suiteName = "SessionStoreTests.\(UUID().uuidString)"
    let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    userDefaults.removePersistentDomain(forName: suiteName)
    return userDefaults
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

private let onboardingSessionBody = """
{
  "user": {
    "id": "user-1",
    "displayName": "Parent",
    "email": "parent@example.test",
    "createdAt": "2026-05-18T00:00:00Z",
    "updatedAt": "2026-05-18T00:00:00Z"
  },
  "accessToken": "access-token",
  "accessTokenExpiresAt": "2026-05-18T01:00:00Z",
  "refreshToken": "new-refresh",
  "refreshTokenExpiresAt": "2026-08-16T00:00:00Z",
  "needsHouseholdOnboarding": true
}
"""

private func householdBootstrapBody(
    householdId: String,
    householdName: String,
    membershipId: String,
    role: String,
    memberJson: String,
    serverVersion: Int
) -> String {
    let members = memberJson.isEmpty ? "" : memberJson
    return """
    {
      "needsHouseholdOnboarding": false,
      "currentUser": {
        "id": "user-1",
        "displayName": "Parent",
        "email": "parent@example.test",
        "createdAt": "2026-05-18T00:00:00Z",
        "updatedAt": "2026-05-18T00:00:00Z"
      },
      "household": {
        "id": "\(householdId)",
        "name": "\(householdName)",
        "version": 1,
        "serverVersion": \(serverVersion)
      },
      "membership": {
        "id": "\(membershipId)",
        "householdId": "\(householdId)",
        "userId": "user-1",
        "role": "\(role)"
      },
      "familyMembers": [\(members)],
      "storageNodes": [],
      "recentGarments": [],
      "permissions": {
        "canManageHousehold": true,
        "canManageInvites": true,
        "canManageMembers": true,
        "canManageStorage": true,
        "canManageGarments": true,
        "canManageGarmentState": true
      },
      "serverTime": "2026-05-18T00:00:00Z",
      "serverVersion": \(serverVersion)
    }
    """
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

private extension HouseholdBootstrap {
    static let phaseTwoCacheFixture = HouseholdBootstrap(
        needsHouseholdOnboarding: false,
        currentUser: AuthUser(
            id: "user-1",
            displayName: "Parent",
            email: "parent@example.test",
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        household: Household(id: "household-cached", name: "Cached Home", version: 1, serverVersion: 7),
        membership: HouseholdMembership(id: "membership-1", householdId: "household-cached", userId: "user-1", role: .admin),
        familyMembers: [],
        storageNodes: [],
        recentGarments: [],
        permissions: PermissionSummary(
            canManageHousehold: true,
            canManageInvites: true,
            canManageMembers: true,
            canManageStorage: true,
            canManageGarments: true,
            canManageGarmentState: true
        ),
        serverTime: Date(timeIntervalSince1970: 0),
        serverVersion: 7
    )
}
