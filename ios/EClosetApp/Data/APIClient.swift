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
        baseURL: URL = URL(string: "http://localhost:3000")!,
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
}

enum APIClientError: Error, Equatable {
    case unhealthyResponse
}

extension APIClient {
    static let preview = APIClient()
}
