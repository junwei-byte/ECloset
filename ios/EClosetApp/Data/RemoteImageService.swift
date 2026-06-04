import Foundation

actor RemoteImageService {
    private struct CachedReadAccess {
        let response: ImageReadAccessResponse
    }

    private var readAccessByImageId: [String: CachedReadAccess] = [:]
    private var dataByImageId: [String: Data] = [:]
    private let refreshLeadTime: TimeInterval

    init(refreshLeadTime: TimeInterval = 30) {
        self.refreshLeadTime = refreshLeadTime
    }

    func imageData(for image: GarmentImage, accessToken: String, apiClient: APIClient) async throws -> Data {
        if let data = dataByImageId[image.id] {
            return data
        }

        do {
            return try await loadImageData(for: image, accessToken: accessToken, apiClient: apiClient, forceRefresh: false)
        } catch {
            readAccessByImageId[image.id] = nil
            return try await loadImageData(for: image, accessToken: accessToken, apiClient: apiClient, forceRefresh: true)
        }
    }

    func clear(imageId: String) {
        readAccessByImageId[imageId] = nil
        dataByImageId[imageId] = nil
    }

    func clearAll() {
        readAccessByImageId.removeAll()
        dataByImageId.removeAll()
    }

    private func loadImageData(
        for image: GarmentImage,
        accessToken: String,
        apiClient: APIClient,
        forceRefresh: Bool
    ) async throws -> Data {
        let readAccess = try await readAccess(for: image, accessToken: accessToken, apiClient: apiClient, forceRefresh: forceRefresh)
        let data = try await apiClient.downloadImageData(from: readAccess.url)
        dataByImageId[image.id] = data
        return data
    }

    private func readAccess(
        for image: GarmentImage,
        accessToken: String,
        apiClient: APIClient,
        forceRefresh: Bool
    ) async throws -> ImageReadAccessResponse {
        if !forceRefresh,
           let cached = readAccessByImageId[image.id],
           cached.response.expiresAt.timeIntervalSinceNow > refreshLeadTime {
            return cached.response
        }

        let response = try await apiClient.createImageReadAccess(id: image.id, accessToken: accessToken)
        readAccessByImageId[image.id] = CachedReadAccess(response: response)
        return response
    }
}
