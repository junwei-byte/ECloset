import SwiftUI

struct GarmentsRecentListView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore

    @Environment(\.colorScheme) private var colorScheme
    @State private var garments: [Garment] = []
    @State private var isShowingForm = false
    @State private var selectedGarment: Garment?
    @State private var pendingDetailUploadPhotos: [GarmentPhotoDraft] = []
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                if let errorMessage {
                    Text(errorMessage)
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.error)
                        .padding(IClosetTheme.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(IClosetTheme.ColorToken.error.opacity(0.1), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
                }

                IClosetSectionHeader(title: "衣物", subtitle: "\(garments.count) 件最近记录") {
                    IClosetButton("添加", systemImage: "plus", variant: .quiet) {
                        isShowingForm = true
                    }
                }

                if garments.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: IClosetTheme.Spacing.sm) {
                        ForEach(garments) { garment in
                            Button {
                                selectedGarment = garment
                            } label: {
                                GarmentRow(garment: garment)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(IClosetTheme.Spacing.md)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
        .navigationTitle("衣物")
        .toolbar {
            Button("添加衣物", systemImage: "plus") {
                isShowingForm = true
            }
        }
        .sheet(isPresented: $isShowingForm) {
            NavigationStack {
                GarmentFormView(
                    mode: .create,
                    preselectedStorageNodeId: nil,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    onSavedWithPhotos: { garment, photos in
                        pendingDetailUploadPhotos = photos
                    selectedGarment = garment
                    Task { await load() }
                    }
                )
            }
        }
        .sheet(item: $selectedGarment) { garment in
            NavigationStack {
                GarmentDetailView(
                    garment: garment,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    initialUploadPhotos: initialUploadPhotos(for: garment)
                ) {
                    pendingDetailUploadPhotos = []
                    Task { await load() }
                }
            }
        }
        .onAppear {
            loadCachedSnapshot()
        }
        .task {
            await load()
        }
        .refreshable {
            await load()
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
            Label("还没有衣物记录", systemImage: "tshirt")
                .font(IClosetTheme.Typography.heading)
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
            Text("添加衣物、归属人、状态和收纳位置后，这里会显示最近记录。")
                .font(IClosetTheme.Typography.body)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            IClosetButton("添加衣物", systemImage: "plus") {
                isShowingForm = true
            }
        }
        .padding(IClosetTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.divider)
        }
    }

    private func load() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        loadCachedSnapshot()
        do {
            let bootstrap = try await apiClient.bootstrap(accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
            garments = bootstrap.recentGarments
            errorMessage = nil
        } catch {
            errorMessage = "暂时无法加载衣物，请检查连接后重试。"
        }
    }

    private func loadCachedSnapshot() {
        guard garments.isEmpty, let cachedGarments = sessionStore.bootstrap?.recentGarments, !cachedGarments.isEmpty else {
            return
        }
        garments = cachedGarments
    }

    private func initialUploadPhotos(for garment: Garment) -> [GarmentPhotoDraft] {
        guard selectedGarment?.id == garment.id else { return [] }
        return pendingDetailUploadPhotos
    }
}

private struct GarmentRow: View {
    let garment: Garment

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .top, spacing: IClosetTheme.Spacing.sm) {
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous)
                    .fill(IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.22 : 0.9))
                    .frame(width: 64, height: 72)
                    .overlay {
                        Image(systemName: "tshirt")
                            .font(.system(size: IClosetTheme.IconSize.lg, weight: .medium))
                            .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                    }

                if (garment.images ?? []).isEmpty == false {
                    Image(systemName: "photo.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(IClosetTheme.ColorToken.success, in: Circle())
                        .padding(5)
                }
            }

            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(garment.name)
                        .font(IClosetTheme.Typography.label)
                        .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                        .lineLimit(2)
                    Spacer()
                    IClosetStatusBadge(title: garment.currentState.label, style: statusStyle)
                }
                Text(garment.ownerDisplayName)
                    .font(IClosetTheme.Typography.caption)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                Text(garment.storageFullPath)
                    .font(IClosetTheme.Typography.caption)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                    .lineLimit(2)
                Text(garment.fitStatus.label)
                    .font(IClosetTheme.Typography.caption)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            }
        }
        .padding(IClosetTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.divider)
        }
        .accessibilityElement(children: .combine)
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
