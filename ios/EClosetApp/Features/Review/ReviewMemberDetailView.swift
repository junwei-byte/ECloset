import SwiftUI

struct ReviewMemberDetailView: View {
    let member: ReviewMemberSummary
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    private let remoteImageService = RemoteImageService()
    var refreshToken: UUID?
    var onSelectGarment: ((ReviewGarment) -> Void)?
    var onChanged: () -> Void

    @State private var query = ReviewGarmentQuery()
    @State private var garments: [ReviewGarment] = []
    @State private var total = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isShowingMoreFilters = false
    @State private var isShowingAddGarment = false
    @State private var createdGarmentDetail: Garment?
    @State private var pendingDetailUploadPhotos: [GarmentPhotoDraft] = []

    var body: some View {
        List {
            headerSection

            if let errorMessage {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(errorMessage)
                                .foregroundStyle(.red)
                            Button("Retry") {
                                Task { await load() }
                            }
                        }
                    }
                }
            }

            Section {
                if isLoading && garments.isEmpty {
                    HStack {
                        ProgressView()
                        Text("Loading")
                            .foregroundStyle(.secondary)
                    }
                } else if garments.isEmpty {
                    emptyState
                } else {
                    ForEach(garments) { garment in
                        if onSelectGarment == nil {
                            NavigationLink {
                                GarmentDetailView(
                                    garment: garment.garment,
                                    apiClient: apiClient,
                                    sessionStore: sessionStore,
                                    initialUploadPhotos: initialUploadPhotos(for: garment.garment)
                                ) {
                                    pendingDetailUploadPhotos = []
                                    Task { await load() }
                                    onChanged()
                                }
                            } label: {
                                ReviewGarmentRowContent(
                                    garment: garment,
                                    apiClient: apiClient,
                                    accessToken: sessionStore.bearerToken(),
                                    remoteImageService: remoteImageService
                                )
                            }
                        } else {
                            ReviewGarmentRow(
                                garment: garment,
                                apiClient: apiClient,
                                accessToken: sessionStore.bearerToken(),
                                remoteImageService: remoteImageService
                            ) {
                                open(garment)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(member.displayName)
        .refreshable {
            await load()
        }
        .sheet(isPresented: $isShowingMoreFilters) {
            NavigationStack {
                moreFilterForm
                    .navigationTitle("Filters")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isShowingMoreFilters = false }
                        }
                }
            }
        }
        .sheet(isPresented: $isShowingAddGarment) {
            NavigationStack {
                GarmentFormView(
                    mode: .create,
                    preselectedStorageNodeId: nil,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    onSavedWithPhotos: { garment, photos in
                        pendingDetailUploadPhotos = photos
                    createdGarmentDetail = garment
                    Task { await load() }
                    onChanged()
                    }
                )
            }
        }
        .sheet(item: $createdGarmentDetail) { garment in
            NavigationStack {
                GarmentDetailView(
                    garment: garment,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    initialUploadPhotos: initialUploadPhotos(for: garment)
                ) {
                    pendingDetailUploadPhotos = []
                    Task { await load() }
                    onChanged()
                }
            }
        }
        .task {
            await load()
        }
        .onChange(of: member.id) { _, _ in
            query.reset()
            garments = []
            total = 0
            Task { await load() }
        }
        .onChange(of: query) { _, _ in
            Task { await load() }
        }
        .onChange(of: refreshToken) { _, _ in
            Task { await load() }
        }
    }

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(member.displayName)
                            .font(.headline)
                        Text(summaryText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isLoading && !garments.isEmpty {
                        ProgressView()
                    }
                }

                Picker("Mode", selection: $query.mode) {
                    ForEach(ReviewMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Menu {
                            ForEach(DefaultDictionaries.seasons) { season in
                                Toggle(season.label, isOn: seasonBinding(season.id))
                            }
                        } label: {
                            Label(seasonFilterLabel, systemImage: "calendar")
                        }

                        Spacer()

                        Button("More Filters", systemImage: "line.3.horizontal.decrease.circle") {
                            isShowingMoreFilters = true
                        }
                    }

                    Picker("Fit", selection: $query.fitStatus) {
                        Text("Any fit").tag(GarmentFitStatus?.none)
                        ForEach(DefaultDictionaries.fitStatuses) { entry in
                            let status = GarmentFitStatus.fromDictionaryId(entry.id)
                            Text(entry.label).tag(Optional(status))
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
    }

    private var moreFilterForm: some View {
        Form {
            Section {
                Picker("Category", selection: $query.categoryKey) {
                    Text("Any category").tag(String?.none)
                    ForEach(DefaultDictionaries.categories) { category in
                        Text(category.label).tag(Optional(category.id))
                    }
                }

                Picker("Storage location", selection: $query.storageNodeId) {
                    Text("Any location").tag(String?.none)
                    ForEach(storageNodes) { node in
                        Text(node.fullPath).tag(Optional(node.id))
                    }
                }
            }

            Section {
                Button("Clear Filters", systemImage: "xmark.circle") {
                    query.reset()
                }
                .disabled(!query.hasActiveFilters)
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if query.mode == .all && !query.hasNarrowingFilters {
            ContentUnavailableView {
                Label("暂无衣物", systemImage: "tshirt")
            } description: {
                Text("为这个家庭成员添加衣物后，就可以在这里整理。")
            } actions: {
                Button("Add Garment", systemImage: "plus") {
                    isShowingAddGarment = true
                }
            }
        } else if query.mode == .pending && !query.hasNarrowingFilters {
            ContentUnavailableView {
                Label("暂无待处理", systemImage: "checkmark.circle")
            } description: {
                Text("这个成员当前没有需要整理的衣物。")
            } actions: {
                Button("查看全部衣物") {
                    query.mode = .all
                }
            }
        } else {
            ContentUnavailableView {
                Label("没有符合条件的衣物", systemImage: "line.3.horizontal.decrease.circle")
            } description: {
                Text("调整筛选条件，或切回待处理/全部。")
            } actions: {
                Button("Clear Filters", systemImage: "xmark.circle") {
                    query.reset()
                }
            }
        }
    }

    private var summaryText: String {
        if isLoading && garments.isEmpty {
            return "Loading garments"
        }
        return query.mode == .pending ? "\(total) pending garments" : "\(total) garments"
    }

    private var seasonFilterLabel: String {
        query.seasonKeys.isEmpty ? "Season" : "\(query.seasonKeys.count) seasons"
    }

    private var storageNodes: [StorageNode] {
        sessionStore.bootstrap?.storageNodes ?? []
    }

    private func seasonBinding(_ id: String) -> Binding<Bool> {
        Binding {
            query.seasonKeys.contains(id)
        } set: { isSelected in
            if isSelected {
                query.seasonKeys.insert(id)
            } else {
                query.seasonKeys.remove(id)
            }
        }
    }

    private func open(_ garment: ReviewGarment) {
        onSelectGarment?(garment)
    }

    private func initialUploadPhotos(for garment: Garment) -> [GarmentPhotoDraft] {
        guard createdGarmentDetail?.id == garment.id else { return [] }
        return pendingDetailUploadPhotos
    }

    private func load() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isLoading = true
        let previousGarments = garments
        defer { isLoading = false }

        do {
            let response = try await apiClient.listReviewGarments(memberId: member.id, query: query, accessToken: accessToken)
            garments = response.items
            total = response.total
            errorMessage = nil
        } catch {
            garments = previousGarments
            errorMessage = "Could not load review data. Check the connection and try again."
        }
    }
}

private struct ReviewGarmentRow: View {
    let garment: ReviewGarment
    let apiClient: APIClient
    let accessToken: String?
    let remoteImageService: RemoteImageService
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            ReviewGarmentRowContent(
                garment: garment,
                apiClient: apiClient,
                accessToken: accessToken,
                remoteImageService: remoteImageService
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ReviewGarmentRowContent: View {
    let garment: ReviewGarment
    let apiClient: APIClient
    let accessToken: String?
    let remoteImageService: RemoteImageService

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RemoteGarmentThumbnailView(
                images: garment.images,
                width: 48,
                height: 48,
                apiClient: apiClient,
                accessToken: accessToken,
                remoteImageService: remoteImageService,
                cornerRadius: 8
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(garment.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)

                if !garment.pendingReasons.isEmpty {
                    ReviewReasonTagGroup(reasons: garment.pendingReasons)
                }

                Text(metadata)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Label(garment.storageFullPath, systemImage: "archivebox")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityLabel("\(garment.name), \(metadata), \(garment.storageFullPath)")
    }

    private var metadata: String {
        "\(categoryLabel) · \(seasonLabels) · \(garment.currentState.label) · \(garment.fitStatus.label)"
    }

    private var categoryLabel: String {
        DefaultDictionaries.categories.first { $0.id == garment.categoryKey }?.label ?? garment.categoryKey
    }

    private var seasonLabels: String {
        garment.seasonKeys
            .map { key in DefaultDictionaries.seasons.first { $0.id == key }?.label ?? key }
            .joined(separator: ", ")
    }
}

private extension ReviewGarmentQuery {
    var hasNarrowingFilters: Bool {
        !seasonKeys.isEmpty || fitStatus != nil || categoryKey != nil || storageNodeId != nil
    }
}
