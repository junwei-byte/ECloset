import SwiftUI
import UIKit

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
    let imageLoader: (GarmentImage) async throws -> Data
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
                    SavedGarmentPhotoTile(
                        image: image,
                        imageLoader: imageLoader,
                        onArchive: onArchive
                    )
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

private struct SavedGarmentPhotoTile: View {
    let image: GarmentImage
    let imageLoader: (GarmentImage) async throws -> Data
    let onArchive: (GarmentImage) -> Void

    @State private var phase: LoadPhase = .loading

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                imageContent
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityLabel(image.isPrimary ? "Primary garment photo" : "Garment photo")

                if image.isPrimary {
                    Image(systemName: "star.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.yellow)
                        .padding(6)
                        .background(.thinMaterial, in: Circle())
                        .padding(6)
                        .accessibilityHidden(true)
                }
            }
            Button("Remove", role: .destructive) {
                onArchive(image)
            }
            .font(.caption)
        }
        .task(id: image.id) {
            await load()
        }
    }

    @ViewBuilder
    private var imageContent: some View {
        switch phase {
        case .loading:
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.12))
                .overlay {
                    ProgressView()
                }
        case .loaded(let uiImage):
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        case .failed:
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.16))
                .overlay {
                    Text("Could not load photo.")
                        .font(.caption2)
                        .multilineTextAlignment(.center)
                        .padding(6)
                }
        }
    }

    private func load() async {
        phase = .loading
        do {
            let data = try await imageLoader(image)
            guard let uiImage = UIImage(data: data) else {
                phase = .failed
                return
            }
            phase = .loaded(uiImage)
        } catch {
            phase = .failed
        }
    }

    private enum LoadPhase {
        case loading
        case loaded(UIImage)
        case failed
    }
}
