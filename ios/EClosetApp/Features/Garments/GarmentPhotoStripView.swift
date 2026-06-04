import SwiftUI
import UIKit

struct GarmentPhotoDraft: Identifiable, Equatable {
    let id = UUID()
    let data: Data
    let fileName: String
    let mimeType: String
}

typealias FailedGarmentPhoto = GarmentPhotoDraft

struct GarmentPhotoStripView: View {
    let images: [GarmentImage]
    let failedPhotos: [FailedGarmentPhoto]
    let isUploading: Bool
    let imageLoader: (GarmentImage) async throws -> Data
    let onRetry: (FailedGarmentPhoto) -> Void
    let onRemoveFailed: (FailedGarmentPhoto) -> Void
    let onArchive: (GarmentImage) -> Void
    let onSetPrimary: (GarmentImage) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: IClosetTheme.Spacing.sm) {
                if images.isEmpty && failedPhotos.isEmpty && !isUploading {
                    emptyPhoto
                }

                ForEach(images) { image in
                    SavedGarmentPhotoTile(
                        image: image,
                        imageLoader: imageLoader,
                        onArchive: onArchive,
                        onSetPrimary: onSetPrimary
                    )
                }

                if isUploading {
                    uploadingTile
                }

                ForEach(failedPhotos) { failed in
                    FailedGarmentPhotoTile(
                        failed: failed,
                        onRetry: onRetry,
                        onRemoveFailed: onRemoveFailed
                    )
                }
            }
            .padding(.vertical, IClosetTheme.Spacing.xxs)
        }
    }

    private var emptyPhoto: some View {
        VStack(spacing: IClosetTheme.Spacing.xs) {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .fill(IClosetTheme.ColorToken.surfaceMuted)
                .frame(width: 160, height: 180)
                .overlay {
                    VStack(spacing: IClosetTheme.Spacing.xs) {
                        Image(systemName: "tshirt")
                            .font(.system(size: 34, weight: .medium))
                        Text("待添加照片")
                            .font(IClosetTheme.Typography.caption)
                    }
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryInk)
                }
        }
        .accessibilityLabel("待添加衣物照片")
    }

    private var uploadingTile: some View {
        VStack(spacing: IClosetTheme.Spacing.sm) {
            ProgressView()
            Text("上传中")
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryInk)
        }
        .frame(width: 160, height: 180)
        .background(IClosetTheme.ColorToken.surfaceMuted, in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .accessibilityLabel("照片上传中")
    }
}

private struct SavedGarmentPhotoTile: View {
    let image: GarmentImage
    let imageLoader: (GarmentImage) async throws -> Data
    let onArchive: (GarmentImage) -> Void
    let onSetPrimary: (GarmentImage) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var phase: LoadPhase = .loading

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            ZStack(alignment: .topTrailing) {
                imageContent
                    .frame(width: 160, height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
                    .accessibilityLabel(image.isPrimary ? "主衣物照片" : "衣物照片")

                if image.isPrimary {
                    IClosetStatusBadge(title: "主图", style: .success)
                        .padding(IClosetTheme.Spacing.xs)
                        .accessibilityHidden(true)
                }
            }

            HStack(spacing: IClosetTheme.Spacing.sm) {
                if !image.isPrimary {
                    Button("设为主图") {
                        onSetPrimary(image)
                    }
                    .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                }

                Button("移除", role: .destructive) {
                    onArchive(image)
                }
                .foregroundStyle(IClosetTheme.ColorToken.error)
            }
            .font(IClosetTheme.Typography.caption)
            .frame(minHeight: 44, alignment: .leading)
        }
        .task(id: image.id) {
            await load()
        }
    }

    @ViewBuilder
    private var imageContent: some View {
        switch phase {
        case .loading:
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .fill(IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.22 : 0.9))
                .overlay {
                    ProgressView()
                }
        case .loaded(let uiImage):
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        case .failed:
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .fill(IClosetTheme.ColorToken.warning.opacity(0.14))
                .overlay {
                    Text("照片加载失败")
                        .font(IClosetTheme.Typography.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(IClosetTheme.ColorToken.warning)
                        .padding(IClosetTheme.Spacing.sm)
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

private struct FailedGarmentPhotoTile: View {
    let failed: FailedGarmentPhoto
    let onRetry: (FailedGarmentPhoto) -> Void
    let onRemoveFailed: (FailedGarmentPhoto) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .fill(IClosetTheme.ColorToken.warning.opacity(0.14))
                .frame(width: 180, height: 132)
                .overlay {
                    VStack(spacing: IClosetTheme.Spacing.xs) {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(IClosetTheme.ColorToken.warning)
                        Text("照片上传失败")
                            .font(IClosetTheme.Typography.caption)
                            .multilineTextAlignment(.center)
                    }
                    .padding(IClosetTheme.Spacing.sm)
                }
            HStack(spacing: IClosetTheme.Spacing.sm) {
                Button("重试") { onRetry(failed) }
                Button("移除", role: .destructive) { onRemoveFailed(failed) }
            }
            .font(IClosetTheme.Typography.caption)
            .frame(minHeight: 44)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("照片上传失败，可重试或移除")
    }
}
