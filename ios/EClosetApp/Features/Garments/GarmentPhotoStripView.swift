import SwiftUI

struct FailedGarmentPhoto: Identifiable, Equatable {
    let id = UUID()
    let data: Data
    let fileName: String
    let mimeType: String
}

struct GarmentPhotoStripView: View {
    let images: [GarmentImage]
    let failedPhotos: [FailedGarmentPhoto]
    let isUploading: Bool
    let onRetry: (FailedGarmentPhoto) -> Void
    let onRemoveFailed: (FailedGarmentPhoto) -> Void
    let onArchive: (GarmentImage) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                if images.isEmpty && failedPhotos.isEmpty && !isUploading {
                    emptyPhoto
                }

                ForEach(images) { image in
                    VStack(alignment: .leading, spacing: 6) {
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.secondary.opacity(0.12))
                                .frame(width: 96, height: 96)
                            Image(systemName: image.isPrimary ? "star.fill" : "photo")
                                .foregroundStyle(image.isPrimary ? .yellow : .secondary)
                                .padding(8)
                        }
                        Button("Remove", role: .destructive) {
                            onArchive(image)
                        }
                        .font(.caption)
                    }
                }

                if isUploading {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text("Uploading")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 96, height: 122)
                }

                ForEach(failedPhotos) { failed in
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.orange.opacity(0.16))
                            .frame(width: 160, height: 72)
                            .overlay {
                                Text("Photo upload failed. Retry or remove it.")
                                    .font(.caption)
                                    .multilineTextAlignment(.center)
                                    .padding(8)
                            }
                        HStack {
                            Button("Retry") { onRetry(failed) }
                            Button("Remove", role: .destructive) { onRemoveFailed(failed) }
                        }
                        .font(.caption)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var emptyPhoto: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.secondary.opacity(0.12))
            .frame(width: 96, height: 96)
            .overlay {
                Image(systemName: "tshirt")
                    .foregroundStyle(.secondary)
            }
    }
}
