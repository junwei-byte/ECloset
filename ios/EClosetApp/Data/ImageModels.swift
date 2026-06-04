import Foundation

enum ImageLifecycleState: String, Codable, Equatable {
    case pendingUpload = "PendingUpload"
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
    let sizeBytes: Int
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

struct CreateImageUploadIntentRequest: Encodable, Equatable {
    let contentType: String
    let sizeBytes: Int
}

struct ImageUploadIntentResponse: Decodable, Equatable {
    let imageId: String
    let uploadUrl: URL
    let uploadExpiresAt: Date
    let method: String
    let contentType: String
    let sizeBytes: Int
}

struct ImageReadAccessResponse: Decodable, Equatable {
    let imageId: String
    let url: URL
    let expiresAt: Date
    let contentType: String
}

extension GarmentImage {
    func withPrimary(_ isPrimary: Bool) -> GarmentImage {
        GarmentImage(
            id: id,
            householdId: householdId,
            garmentId: garmentId,
            objectKey: objectKey,
            thumbnailSmallKey: thumbnailSmallKey,
            thumbnailMediumKey: thumbnailMediumKey,
            contentType: contentType,
            sizeBytes: sizeBytes,
            width: width,
            height: height,
            sortOrder: sortOrder,
            isPrimary: isPrimary,
            lifecycleState: lifecycleState,
            createdAt: createdAt,
            updatedAt: updatedAt,
            version: version
        )
    }
}
