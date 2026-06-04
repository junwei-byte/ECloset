import Foundation
import UIKit

struct GarmentPreparedImageUpload: Equatable {
    let data: Data
    let contentType: String
}

enum GarmentImageUploadStage: String, Equatable {
    case prepare
    case intent
    case upload
    case confirm
}

struct GarmentImageUploadError: LocalizedError, Equatable {
    let stage: GarmentImageUploadStage

    var errorDescription: String? {
        "Photo upload failed during \(stage.rawValue)."
    }
}

struct GarmentImageUploadService {
    static let maxUploadBytes = 10 * 1024 * 1024

    private let compressionQualities: [CGFloat]

    init(compressionQualities: [CGFloat] = [0.92, 0.86, 0.78, 0.7, 0.62, 0.54, 0.46]) {
        self.compressionQualities = compressionQualities
    }

    func prepareJPEGUpload(from sourceData: Data) throws -> GarmentPreparedImageUpload {
        guard let image = UIImage(data: sourceData) else {
            throw GarmentImageUploadError(stage: .prepare)
        }

        for quality in compressionQualities {
            guard let jpegData = image.jpegData(compressionQuality: quality) else {
                continue
            }
            if jpegData.count <= Self.maxUploadBytes {
                return GarmentPreparedImageUpload(data: jpegData, contentType: "image/jpeg")
            }
        }

        throw GarmentImageUploadError(stage: .prepare)
    }

    func upload(
        sourceData: Data,
        garmentId: String,
        accessToken: String,
        apiClient: APIClient
    ) async throws -> GarmentImage {
        let prepared: GarmentPreparedImageUpload
        do {
            prepared = try prepareJPEGUpload(from: sourceData)
        } catch {
            throw GarmentImageUploadError(stage: .prepare)
        }

        let intent: ImageUploadIntentResponse
        do {
            intent = try await apiClient.createImageUploadIntent(
                garmentId: garmentId,
                contentType: prepared.contentType,
                sizeBytes: prepared.data.count,
                accessToken: accessToken
            )
        } catch {
            throw GarmentImageUploadError(stage: .intent)
        }

        do {
            try await apiClient.uploadImageData(to: intent.uploadUrl, contentType: intent.contentType, data: prepared.data)
        } catch {
            throw GarmentImageUploadError(stage: .upload)
        }

        do {
            return try await apiClient.confirmImageUpload(id: intent.imageId, accessToken: accessToken)
        } catch {
            throw GarmentImageUploadError(stage: .confirm)
        }
    }
}
