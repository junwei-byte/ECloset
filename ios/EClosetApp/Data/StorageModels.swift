import Foundation

struct StorageNode: Codable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let parentId: String?
    let name: String
    let fullPath: String
    let pathDepth: Int
    let sortOrder: Int
    let directGarmentCount: Int
    let subtreeGarmentCount: Int
    let createdAt: Date
    let updatedAt: Date
    let version: Int
}

struct CreateStorageNodeRequest: Encodable {
    let parentId: String?
    let name: String
    let sortOrder: Int?
}

struct UpdateStorageNodeRequest: Encodable {
    let name: String?
    let sortOrder: Int?
}

struct MoveStorageNodeRequest: Encodable {
    let parentId: String?
    let sortOrder: Int?
}

struct StorageNodeDirectGarmentsResponse: Decodable, Equatable {
    let storageNodeId: String
    let garments: [StorageDirectGarment]
}

struct StorageDirectGarment: Decodable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let familyMemberId: String
    let storageNodeId: String
    let name: String
    let categoryKey: String
    let seasonKeys: [String]
    let sizeNote: String?
    let fitStatus: String
    let currentState: String
    let createdAt: Date
    let updatedAt: Date
    let version: Int
}
