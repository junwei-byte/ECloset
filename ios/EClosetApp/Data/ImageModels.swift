import Foundation

enum ImageLifecycleState: String, Codable, Equatable {
    case active = "Active"
    case pendingDeletion = "PendingDeletion"
    case deleted = "Deleted"
}

struct GarmentImage: Codable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let garmentId: String
    let objectKey: String
    let thumbnailSmallKey: String
    let thumbnailMediumKey: String
    let contentType: String
    let width: Int
    let height: Int
    let sortOrder: Int
    let isPrimary: Bool
    let lifecycleState: ImageLifecycleState
    let createdAt: Date
    let updatedAt: Date
    let version: Int
}

struct GarmentImagesResponse: Decodable, Equatable {
    let garmentId: String
    let images: [GarmentImage]
}
