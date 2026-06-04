import SwiftUI

struct GarmentSearchResultRow: View {
    let garment: Garment
    let apiClient: APIClient
    let accessToken: String?
    let remoteImageService: RemoteImageService
    let onOpenDetail: () -> Void
    let onOpenStorage: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
            Button(action: onOpenDetail) {
                HStack(alignment: .top, spacing: IClosetTheme.Spacing.sm) {
                    thumbnail

                    VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
                        HStack(alignment: .firstTextBaseline, spacing: IClosetTheme.Spacing.xs) {
                            Text(garment.name)
                                .font(IClosetTheme.Typography.label)
                                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                                .lineLimit(2)
                            Spacer(minLength: IClosetTheme.Spacing.xs)
                            IClosetStatusBadge(title: garment.currentState.label, style: statusStyle)
                        }

                        Text(garment.ownerDisplayName)
                            .font(IClosetTheme.Typography.caption)
                            .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                            .lineLimit(1)

                        HStack(spacing: IClosetTheme.Spacing.xs) {
                            Label(garment.fitStatus.label, systemImage: "ruler")
                            Label(photoSignal, systemImage: "photo")
                        }
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(garment.name)，\(garment.ownerDisplayName)，\(garment.currentState.label)，\(garment.fitStatus.label)，\(garment.storageFullPath)")

            Button(action: onOpenStorage) {
                HStack(alignment: .top, spacing: IClosetTheme.Spacing.xs) {
                    Image(systemName: "archivebox")
                        .frame(width: IClosetTheme.IconSize.md)
                    Text(garment.storageFullPath)
                        .lineLimit(2)
                    Spacer(minLength: IClosetTheme.Spacing.xs)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                }
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("打开收纳位置 \(garment.storageFullPath)")
        }
        .padding(IClosetTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.divider)
        }
    }

    private var thumbnail: some View {
        RemoteGarmentThumbnailView(
            images: garment.images,
            width: 64,
            height: 72,
            apiClient: apiClient,
            accessToken: accessToken,
            remoteImageService: remoteImageService
        )
    }

    private var hasPhoto: Bool {
        (garment.images ?? []).isEmpty == false
    }

    private var photoSignal: String {
        hasPhoto ? "有照片" : "待补照片"
    }

    private var statusStyle: IClosetStatusStyle {
        switch garment.currentState {
        case .inCloset:
            .success
        case .toWash:
            .warning
        case .lentOut:
            .info
        case .declutterCandidate:
            .error
        }
    }
}
