import SwiftUI
import UIKit

struct RemoteGarmentThumbnailView: View {
    let images: [GarmentImage]?
    let width: CGFloat
    let height: CGFloat
    let apiClient: APIClient
    let accessToken: String?
    let remoteImageService: RemoteImageService
    var cornerRadius: CGFloat = IClosetTheme.Radius.sm

    @Environment(\.colorScheme) private var colorScheme
    @State private var phase: LoadPhase = .placeholder

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            thumbnailContent
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))

            if selectedImage != nil {
                Image(systemName: "photo.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(5)
                    .background(IClosetTheme.ColorToken.success, in: Circle())
                    .padding(5)
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
        .task(id: selectedImage?.id ?? "no-photo") {
            await load()
        }
    }

    @ViewBuilder
    private var thumbnailContent: some View {
        switch phase {
        case .placeholder, .failed:
            placeholder
        case .loading:
            placeholder
                .overlay {
                    ProgressView()
                }
        case .loaded(let image):
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        }
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.24 : 0.9))
            .overlay {
                Image(systemName: "tshirt")
                    .font(.system(size: IClosetTheme.IconSize.lg, weight: .medium))
                    .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
            }
    }

    private var selectedImage: GarmentImage? {
        (images ?? [])
            .filter { $0.lifecycleState == .active }
            .sorted { lhs, rhs in
                if lhs.isPrimary != rhs.isPrimary {
                    return lhs.isPrimary
                }
                return lhs.sortOrder < rhs.sortOrder
            }
            .first
    }

    private func load() async {
        guard let selectedImage else {
            phase = .placeholder
            return
        }
        guard let accessToken else {
            phase = .failed
            return
        }

        phase = .loading
        do {
            let data = try await remoteImageService.imageData(for: selectedImage, accessToken: accessToken, apiClient: apiClient)
            guard let image = UIImage(data: data) else {
                phase = .failed
                return
            }
            phase = .loaded(image)
        } catch {
            phase = .failed
        }
    }

    private enum LoadPhase {
        case placeholder
        case loading
        case loaded(UIImage)
        case failed
    }
}
