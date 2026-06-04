import PhotosUI
import SwiftUI

struct GarmentDetailView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onChanged: () -> Void
    private let remoteImageService: RemoteImageService
    private let imageUploadService: GarmentImageUploadService

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @State private var garment: Garment
    @State private var images: [GarmentImage] = []
    @State private var pendingUploadPhotos: [FailedGarmentPhoto]
    @State private var failedPhotos: [FailedGarmentPhoto] = []
    @State private var recentHistory: [GarmentStateHistory] = []
    @State private var historyTotal = 0
    @State private var historyHasMore = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isShowingEdit = false
    @State private var isShowingPhotoOptions = false
    @State private var isShowingPhotoLibrary = false
    @State private var isShowingCamera = false
    @State private var isShowingArchiveConfirmation = false
    @State private var isShowingStateNote = false
    @State private var isUploadingPhoto = false
    @State private var isTransitioningState = false
    @State private var pendingState: GarmentLifecycleState?
    @State private var transitionNote = ""
    @State private var errorMessage: String?
    @State private var successMessage: String?

    init(
        garment: Garment,
        apiClient: APIClient,
        sessionStore: SessionStore,
        initialUploadPhotos: [FailedGarmentPhoto] = [],
        remoteImageService: RemoteImageService = RemoteImageService(),
        imageUploadService: GarmentImageUploadService = GarmentImageUploadService(),
        onChanged: @escaping () -> Void
    ) {
        self.apiClient = apiClient
        self.sessionStore = sessionStore
        self.remoteImageService = remoteImageService
        self.imageUploadService = imageUploadService
        self.onChanged = onChanged
        _garment = State(initialValue: garment)
        _pendingUploadPhotos = State(initialValue: initialUploadPhotos)
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularContent
            } else {
                compactContent
            }
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
        .navigationTitle("衣物")
        .task {
            await loadImages()
            await loadRecentHistory()
            await processUploadQueueIfNeeded()
        }
        .garmentPhotoPicker(isPresented: $isShowingPhotoLibrary, selectedItem: $selectedPhotoItem)
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task { await upload(item) }
        }
        .sheet(isPresented: $isShowingCamera) {
            CameraCaptureView { data in
                isShowingCamera = false
                Task { await enqueueUpload(data: data, fileName: "camera-photo.jpg", mimeType: "image/jpeg") }
            } onCancel: {
                isShowingCamera = false
            }
        }
        .sheet(isPresented: $isShowingEdit) {
            NavigationStack {
                GarmentFormView(
                    mode: .edit(garment),
                    preselectedStorageNodeId: nil,
                    apiClient: apiClient,
                    sessionStore: sessionStore
                ) { updatedGarment in
                    garment = updatedGarment
                    onChanged()
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $isShowingStateNote) {
            StateTransitionNoteSheet(
                targetState: pendingState ?? garment.currentState,
                note: $transitionNote,
                onUpdate: { note in
                    guard let pendingState else { return }
                    Task { await transition(to: pendingState, note: note) }
                },
                onSkip: {
                    guard let pendingState else { return }
                    Task { await transition(to: pendingState, note: nil) }
                }
            )
        }
        .confirmationDialog("归档衣物", isPresented: $isShowingArchiveConfirmation, titleVisibility: .visible) {
            Button("归档衣物", role: .destructive) {
                Task { await archive() }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("添加照片", isPresented: $isShowingPhotoOptions, titleVisibility: .visible) {
            Button("拍照") {
                isShowingCamera = true
            }
            Button("从照片图库选择") {
                isShowingPhotoLibrary = true
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var compactContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                photoSection
                summarySection
                metadataSection
                stateWorkflowSection
                recentHistorySection
                actionsSection
                messagesSection
            }
            .padding(IClosetTheme.Spacing.md)
        }
    }

    private var regularContent: some View {
        ScrollView {
            HStack(alignment: .top, spacing: IClosetTheme.Spacing.lg) {
                VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                    photoSection
                    actionsSection
                    messagesSection
                }
                .frame(minWidth: 340, idealWidth: 420, maxWidth: 520)

                VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                    summarySection
                    metadataSection
                    stateWorkflowSection
                    recentHistorySection
                }
                .frame(maxWidth: .infinity)
            }
            .padding(IClosetTheme.Spacing.lg)
        }
    }

    private var photoSection: some View {
        GarmentDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                IClosetSectionHeader(title: "照片", subtitle: "\(images.count) / 5 张") {
                    IClosetStatusBadge(title: images.isEmpty ? "待补照片" : "已记录", style: images.isEmpty ? .warning : .success)
                }

                GarmentPhotoStripView(
                    images: images,
                    failedPhotos: failedPhotos,
                    isUploading: isUploadingPhoto,
                    imageLoader: loadImageContent,
                    onRetry: { failed in Task { await upload(failed) } },
                    onRemoveFailed: { failed in failedPhotos.removeAll { $0.id == failed.id } },
                    onArchive: { image in Task { await archiveImage(image) } },
                    onSetPrimary: { image in Task { await setPrimaryImage(image) } }
                )
                .frame(minHeight: 232)

                IClosetButton("添加照片", systemImage: "camera", variant: .secondary) {
                    isShowingPhotoOptions = true
                }
                .disabled(images.count >= 5)

                if images.count >= 5 {
                    Text("每件衣物最多保留 5 张活跃照片。")
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                }
            }
        }
    }

    private var summarySection: some View {
        GarmentDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                HStack(alignment: .top, spacing: IClosetTheme.Spacing.sm) {
                    VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
                        Text(garment.name)
                            .font(IClosetTheme.Typography.heading)
                            .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                        Text(garment.storageFullPath)
                            .font(IClosetTheme.Typography.caption)
                            .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                            .lineLimit(3)
                    }
                    Spacer(minLength: IClosetTheme.Spacing.sm)
                    IClosetStatusBadge(title: garment.currentState.label, style: currentStateStyle)
                }

                HStack(spacing: IClosetTheme.Spacing.sm) {
                    IClosetMetricCard(title: "归属人", value: garment.ownerDisplayName, systemImage: "person", detail: "家庭成员", status: .neutral)
                    IClosetMetricCard(title: "适穿", value: garment.fitStatus.label, systemImage: "ruler", detail: garment.sizeNote?.isEmpty == false ? garment.sizeNote : "未填写尺码", status: .info)
                }
            }
        }
    }

    private var metadataSection: some View {
        GarmentDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "关键资料", subtitle: "用于查找、换季和整理")
                DetailRow(label: "分类", value: label(for: garment.categoryKey, in: DefaultDictionaries.categories))
                DetailRow(label: "季节", value: garment.seasonKeys.map { label(for: $0, in: DefaultDictionaries.seasons) }.joined(separator: "、"))
                DetailRow(label: "尺码备注", value: garment.sizeNote?.isEmpty == false ? garment.sizeNote! : "未填写")
                DetailRow(label: "收纳路径", value: garment.storageFullPath)
                DetailRow(label: "更新时间", value: garment.updatedAt.formatted(date: .abbreviated, time: .shortened))
            }
        }
    }

    private var stateWorkflowSection: some View {
        GarmentDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "状态流转", subtitle: "记录清洗、借出和整理状态")
                ForEach(GarmentLifecycleState.allCases) { state in
                    Button {
                        pendingState = state
                        transitionNote = ""
                        errorMessage = nil
                        successMessage = nil
                        isShowingStateNote = true
                    } label: {
                        HStack(spacing: IClosetTheme.Spacing.sm) {
                            Image(systemName: state.systemImageName)
                                .frame(width: IClosetTheme.IconSize.md)
                            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                                Text(state.label)
                                    .font(IClosetTheme.Typography.label)
                                if state == garment.currentState {
                                    Text("当前状态")
                                        .font(IClosetTheme.Typography.caption)
                                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                                }
                            }
                            Spacer()
                            if state == garment.currentState {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(IClosetTheme.ColorToken.success)
                            }
                        }
                        .frame(minHeight: 52)
                        .foregroundStyle(state == garment.currentState ? IClosetTheme.ColorToken.accentPrimary : IClosetTheme.ColorToken.primaryText(for: colorScheme))
                        .padding(.horizontal, IClosetTheme.Spacing.sm)
                        .background(state == garment.currentState ? IClosetTheme.ColorToken.accentPrimary.opacity(0.1) : IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.18 : 0.58), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(state == garment.currentState || isTransitioningState)
                }

                if isTransitioningState {
                    HStack(spacing: IClosetTheme.Spacing.sm) {
                        ProgressView()
                        Text("正在更新状态")
                            .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                    }
                    .font(IClosetTheme.Typography.caption)
                }
            }
        }
    }

    private var recentHistorySection: some View {
        GarmentDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "最近历史", subtitle: "\(historyTotal) 条状态记录")
                if recentHistory.isEmpty {
                    Text("还没有状态历史")
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                        .frame(minHeight: 44, alignment: .leading)
                } else {
                    ForEach(recentHistory) { history in
                        GarmentStateHistoryRowView(history: history)
                    }
                    if historyHasMore {
                        NavigationLink {
                            GarmentStateHistoryView(
                                garmentId: garment.id,
                                apiClient: apiClient,
                                sessionStore: sessionStore
                            )
                        } label: {
                            HStack {
                                Text("查看全部历史")
                                Spacer()
                                Text("\(historyTotal)")
                                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                            }
                            .frame(minHeight: 44)
                        }
                    }
                }
            }
        }
    }

    private var actionsSection: some View {
        GarmentDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "操作", subtitle: "编辑资料或归档衣物")
                IClosetButton("编辑", systemImage: "pencil", variant: .secondary) {
                    isShowingEdit = true
                }
                IClosetButton("归档衣物", systemImage: "archivebox", variant: .destructive) {
                    isShowingArchiveConfirmation = true
                }
            }
        }
    }

    @ViewBuilder
    private var messagesSection: some View {
        if let successMessage {
            messageBanner(successMessage, style: .success)
        }
        if let errorMessage {
            messageBanner(errorMessage, style: .error)
        }
    }

    private func messageBanner(_ message: String, style: IClosetStatusStyle) -> some View {
        HStack(spacing: IClosetTheme.Spacing.sm) {
            Image(systemName: style.symbolName)
            Text(message)
                .font(IClosetTheme.Typography.caption)
            Spacer(minLength: IClosetTheme.Spacing.xs)
        }
        .foregroundStyle(style.tint)
        .padding(IClosetTheme.Spacing.md)
        .background(style.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
    }

    private var currentStateStyle: IClosetStatusStyle {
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

    private func loadImages() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            images = try await apiClient.listGarmentImages(garmentId: garment.id, accessToken: accessToken).images
        } catch {
            images = []
        }
    }

    private func loadRecentHistory() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            let response = try await apiClient.listGarmentStateHistory(
                garmentId: garment.id,
                limit: 5,
                offset: 0,
                accessToken: accessToken
            )
            recentHistory = response.history
            historyTotal = response.total
            historyHasMore = response.hasMore
        } catch {
            recentHistory = []
            historyTotal = 0
            historyHasMore = false
        }
    }

    private func transition(to state: GarmentLifecycleState, note: String?) async {
        guard state != garment.currentState else { return }
        guard let accessToken = sessionStore.bearerToken() else { return }

        isTransitioningState = true
        errorMessage = nil
        successMessage = nil
        defer {
            isTransitioningState = false
            pendingState = nil
        }

        do {
            let response = try await apiClient.transitionGarmentState(
                garmentId: garment.id,
                newState: state,
                note: note,
                accessToken: accessToken
            )
            garment = response.garment
            recentHistory = response.recentHistory
            historyTotal = response.total
            historyHasMore = response.hasMore
            successMessage = "状态已更新。"
            onChanged()
        } catch {
            errorMessage = "暂时无法更新状态，请检查连接后重试。"
        }
    }

    private func upload(_ item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self) {
                await enqueueUpload(data: data, fileName: "library-photo.jpg", mimeType: "image/jpeg")
            }
        } catch {
            errorMessage = "照片暂时无法上传，请稍后重试。"
        }
        selectedPhotoItem = nil
    }

    private func upload(_ failed: FailedGarmentPhoto) async {
        failedPhotos.removeAll { $0.id == failed.id }
        await enqueueUpload(data: failed.data, fileName: failed.fileName, mimeType: failed.mimeType)
    }

    private func enqueueUpload(data: Data, fileName: String, mimeType: String) async {
        pendingUploadPhotos.append(FailedGarmentPhoto(data: data, fileName: fileName, mimeType: mimeType))
        await processUploadQueueIfNeeded()
    }

    private func processUploadQueueIfNeeded() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        guard !isUploadingPhoto else { return }
        guard !pendingUploadPhotos.isEmpty else { return }

        isUploadingPhoto = true
        defer { isUploadingPhoto = false }

        while !pendingUploadPhotos.isEmpty {
            let pending = pendingUploadPhotos.removeFirst()
            do {
                let image = try await imageUploadService.upload(
                    sourceData: pending.data,
                    garmentId: garment.id,
                    accessToken: accessToken,
                    apiClient: apiClient
                )
                images.append(image)
                images.sort { $0.sortOrder < $1.sortOrder }
                errorMessage = nil
                onChanged()
            } catch {
                failedPhotos.append(pending)
                errorMessage = "照片暂时无法上传，请稍后重试。"
            }
        }
    }

    private func archiveImage(_ image: GarmentImage) async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        let previousImages = images
        images.removeAll { $0.id == image.id }

        do {
            _ = try await apiClient.archiveGarmentImage(id: image.id, accessToken: accessToken)
            await remoteImageService.clear(imageId: image.id)
            onChanged()
        } catch {
            images = previousImages
            errorMessage = "照片暂时无法移除，请稍后重试。"
        }
    }

    private func setPrimaryImage(_ image: GarmentImage) async {
        guard !image.isPrimary else { return }
        guard let accessToken = sessionStore.bearerToken() else { return }

        do {
            let updated = try await apiClient.setPrimaryGarmentImage(id: image.id, accessToken: accessToken)
            images = images
                .map { current in
                    current.id == updated.id ? updated : current.withPrimary(false)
                }
                .sorted { $0.sortOrder < $1.sortOrder }
            onChanged()
        } catch {
            errorMessage = "暂时无法更新主图，请稍后重试。"
        }
    }

    private func loadImageContent(_ image: GarmentImage) async throws -> Data {
        guard let accessToken = sessionStore.bearerToken() else {
            throw APIClientError.unhealthyResponse
        }
        return try await remoteImageService.imageData(for: image, accessToken: accessToken, apiClient: apiClient)
    }

    private func archive() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            _ = try await apiClient.archiveGarment(id: garment.id, accessToken: accessToken)
            onChanged()
            dismiss()
        } catch {
            errorMessage = "暂时无法归档，请检查连接后重试。"
        }
    }
}

private struct GarmentDetailSurface<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
            content
        }
        .padding(IClosetTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.divider)
        }
    }
}

private struct DetailRow: View {
    @Environment(\.colorScheme) private var colorScheme

    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: IClosetTheme.Spacing.md) {
            Text(label)
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            Spacer(minLength: IClosetTheme.Spacing.md)
            Text(value)
                .font(IClosetTheme.Typography.label)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
        }
        .frame(minHeight: 36)
    }
}

private func label(for id: String, in entries: [DictionaryFallbackEntry]) -> String {
    entries.first { $0.id == id }?.label ?? id
}
