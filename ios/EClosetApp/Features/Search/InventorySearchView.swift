import SwiftUI

struct InventorySearchView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    private let remoteImageService = RemoteImageService()

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = GarmentSearchQuery()
    @State private var results: [Garment] = []
    @State private var total = 0
    @State private var selectedGarment: Garment?
    @State private var pendingDetailUploadPhotos: [GarmentPhotoDraft] = []
    @State private var selectedStorageNodeID: String?
    @State private var storageRoute: StorageRoute?
    @State private var isShowingFilters = false
    @State private var isShowingAddGarment = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .navigationTitle("总览")
        .toolbar {
            Button("添加衣物", systemImage: "plus") {
                isShowingAddGarment = true
            }
        }
        .sheet(isPresented: $isShowingFilters) {
            NavigationStack {
                GarmentSearchFilterView(
                    query: $query,
                    familyMembers: familyMembers,
                    storageNodes: storageNodes,
                    onClear: clearFilters
                )
                .navigationTitle("筛选")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { isShowingFilters = false }
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingAddGarment) {
            NavigationStack {
                GarmentFormView(
                    mode: .create,
                    preselectedStorageNodeId: selectedStorageNodeID,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    onSavedWithPhotos: { garment, photos in
                        pendingDetailUploadPhotos = photos
                    selectedGarment = garment
                    scheduleSearch(delayNanoseconds: 0)
                    }
                )
            }
        }
        .sheet(item: compactSelectedGarment) { garment in
            NavigationStack {
                GarmentDetailView(
                    garment: garment,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    initialUploadPhotos: initialUploadPhotos(for: garment)
                ) {
                    pendingDetailUploadPhotos = []
                    scheduleSearch(delayNanoseconds: 0)
                }
            }
        }
        .navigationDestination(item: $storageRoute) { route in
            StorageRootView(apiClient: apiClient, sessionStore: sessionStore, initialSelectedNodeID: route.id)
        }
        .onAppear {
            loadCachedSnapshot()
        }
        .task {
            await search()
        }
        .onChange(of: query) { _, _ in
            scheduleSearch()
        }
    }

    private var compactLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.lg) {
                dashboardPanel(isRegular: false)
                searchCommandSurface

                if let errorMessage {
                    errorBanner(errorMessage)
                }

                resultsPanel
            }
            .padding(IClosetTheme.Spacing.md)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
        .refreshable {
            await search()
        }
    }

    private var regularLayout: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: IClosetTheme.Spacing.lg) {
                    dashboardPanel(isRegular: true)

                    IClosetSurface {
                        IClosetSectionHeader(title: "详细筛选", subtitle: "归属人、分类、季节、状态与位置")
                        GarmentSearchFilterView(
                            query: $query,
                            familyMembers: familyMembers,
                            storageNodes: storageNodes,
                            onClear: clearFilters
                        )
                    }
                }
                .padding(IClosetTheme.Spacing.md)
            }
            .frame(minWidth: 320, idealWidth: 380, maxWidth: 440)

            Divider()

            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                searchCommandSurface
                    .padding(.horizontal, IClosetTheme.Spacing.md)
                    .padding(.top, IClosetTheme.Spacing.md)

                if let errorMessage {
                    errorBanner(errorMessage)
                        .padding(.horizontal, IClosetTheme.Spacing.md)
                }

                ScrollView {
                    resultsPanel
                        .padding(.horizontal, IClosetTheme.Spacing.md)
                        .padding(.bottom, IClosetTheme.Spacing.md)
                }
                .refreshable {
                    await search()
                }
            }
            .frame(minWidth: 380, idealWidth: 460)

            Divider()

            detailColumn
                .frame(minWidth: 420, maxWidth: .infinity)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }

    private func dashboardPanel(isRegular: Bool) -> some View {
        IClosetSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                IClosetSectionHeader(
                    title: sessionStore.bootstrap?.household?.name ?? "家庭衣橱",
                    subtitle: dashboardSubtitle
                ) {
                    IClosetStatusBadge(title: syncStatusTitle, style: syncStatusStyle)
                }

                LazyVGrid(columns: metricColumns(isRegular: isRegular), spacing: IClosetTheme.Spacing.sm) {
                    IClosetMetricCard(title: "衣物", value: "\(dashboardGarmentCount)", systemImage: "tshirt", detail: "已加载记录", status: .success)
                    IClosetMetricCard(title: "收纳点", value: "\(storageNodes.count)", systemImage: "archivebox", detail: "树形位置", status: .info)
                    IClosetMetricCard(title: "待清洗", value: "\(toWashCount)", systemImage: "washer", detail: "来自已加载衣物", status: toWashCount > 0 ? .warning : .neutral)
                    IClosetMetricCard(title: "有照片", value: "\(photoBackedCount)", systemImage: "photo", detail: "照片状态信号", status: photoBackedCount > 0 ? .success : .neutral)
                }

                if hasInventoryData {
                    recentActivity
                } else {
                    emptyDashboardGuide
                }

                quickActions
            }
        }
    }

    private var searchCommandSurface: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
            IClosetGlassToolbar {
                HStack(spacing: IClosetTheme.Spacing.xs) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                    TextField("搜索衣物、分类、位置", text: $query.keyword)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(IClosetTheme.Typography.body)
                        .submitLabel(.search)
                }
            } trailing: {
                Button {
                    isShowingFilters = true
                } label: {
                    Label("筛选", systemImage: "line.3.horizontal.decrease.circle")
                        .font(IClosetTheme.Typography.label)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("打开筛选")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: IClosetTheme.Spacing.xs) {
                    ForEach(activeFilterChips) { chip in
                        IClosetChip(chip.title, systemImage: chip.systemImage, isSelected: chip.isSelected)
                    }
                }
                .padding(.vertical, IClosetTheme.Spacing.xxs)
            }

            Text(summaryText)
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
        }
    }

    private var resultsPanel: some View {
        IClosetSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                IClosetSectionHeader(title: "衣物结果", subtitle: resultSubtitle) {
                    if query.hasActiveFilters {
                        Button("清除") {
                            clearFilters()
                        }
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                        .frame(minHeight: 44)
                    }
                }

                if results.isEmpty && !isLoading {
                    emptyState
                } else {
                    LazyVStack(spacing: IClosetTheme.Spacing.sm) {
                        resultRows
                    }
                }
            }
        }
    }

    private var recentActivity: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
            IClosetSectionHeader(title: "最近活动", subtitle: "来自当前已同步的衣物记录")
            ForEach(recentDashboardGarments) { garment in
                HStack(spacing: IClosetTheme.Spacing.sm) {
                    Image(systemName: "tshirt")
                        .frame(width: 36, height: 36)
                        .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                        .background(IClosetTheme.ColorToken.surfaceMuted, in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous))
                    VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                        Text(garment.name)
                            .font(IClosetTheme.Typography.label)
                            .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                            .lineLimit(1)
                        Text("\(garment.ownerDisplayName) · \(garment.currentState.label)")
                            .font(IClosetTheme.Typography.caption)
                            .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                            .lineLimit(1)
                    }
                    Spacer(minLength: IClosetTheme.Spacing.xs)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var emptyDashboardGuide: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            Label("还没有衣物记录", systemImage: "tray")
                .font(IClosetTheme.Typography.heading)
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
            Text("添加衣物、归属人和收纳位置后，iCloset 会帮助全家快速找到它们。")
                .font(IClosetTheme.Typography.body)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(IClosetTheme.Spacing.md)
        .background(IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.18 : 0.72), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
    }

    private var quickActions: some View {
        HStack(spacing: IClosetTheme.Spacing.sm) {
            IClosetButton("添加衣物", systemImage: "plus") {
                isShowingAddGarment = true
            }
            IClosetButton("刷新", systemImage: "arrow.clockwise", variant: .secondary, isLoading: isLoading) {
                Task { await search() }
            }
            if query.hasActiveFilters {
                IClosetButton("清除筛选", systemImage: "xmark.circle", variant: .quiet) {
                    clearFilters()
                }
            }
        }
    }

    @ViewBuilder
    private var resultRows: some View {
        ForEach(results) { garment in
            GarmentSearchResultRow(
                garment: garment,
                apiClient: apiClient,
                accessToken: sessionStore.bearerToken(),
                remoteImageService: remoteImageService,
                onOpenDetail: { selectedGarment = garment },
                onOpenStorage: {
                    openStorageLocation(garment.storageNodeId)
                }
            )
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
            Label(query.hasActiveFilters ? "没有符合筛选的衣物" : "还没有衣物记录", systemImage: query.hasActiveFilters ? "magnifyingglass" : "tshirt")
                .font(IClosetTheme.Typography.heading)
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
            Text(query.hasActiveFilters ? "调整搜索或清除筛选后再查看全家的衣物。" : "先添加一件衣物，并指定归属人和收纳位置。")
                .font(IClosetTheme.Typography.body)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            HStack(spacing: IClosetTheme.Spacing.sm) {
                if query.hasActiveFilters {
                    IClosetButton("清除筛选", systemImage: "xmark.circle", variant: .secondary) {
                        clearFilters()
                    }
                }
                IClosetButton("添加衣物", systemImage: "plus") {
                    isShowingAddGarment = true
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var detailColumn: some View {
        if let selectedGarment {
            NavigationStack {
                GarmentDetailView(
                    garment: selectedGarment,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    initialUploadPhotos: initialUploadPhotos(for: selectedGarment)
                ) {
                    pendingDetailUploadPhotos = []
                    scheduleSearch(delayNanoseconds: 0)
                }
            }
        } else if let selectedStorageNodeID, let selectedStorageNode {
            ScrollView {
                IClosetSurface {
                    VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                        IClosetSectionHeader(title: "选中位置", subtitle: selectedStorageNode.fullPath)
                        HStack(spacing: IClosetTheme.Spacing.sm) {
                            IClosetMetricCard(title: "直属衣物", value: "\(selectedStorageNode.directGarmentCount)", systemImage: "tshirt", detail: "当前节点", status: .info)
                            IClosetMetricCard(title: "总衣物", value: "\(selectedStorageNode.subtreeGarmentCount)", systemImage: "archivebox", detail: "含子位置", status: .success)
                        }
                        NavigationLink {
                            StorageRootView(apiClient: apiClient, sessionStore: sessionStore, initialSelectedNodeID: selectedStorageNodeID)
                        } label: {
                            Label("打开收纳位置", systemImage: "archivebox")
                                .font(IClosetTheme.Typography.label)
                                .frame(minHeight: 44)
                        }
                    }
                }
                .padding(IClosetTheme.Spacing.md)
            }
            .background(IClosetTheme.ColorToken.background(for: colorScheme))
        } else {
            ContentUnavailableView("选择一件衣物", systemImage: "tshirt", description: Text("从结果中打开衣物，或查看对应收纳位置。"))
                .background(IClosetTheme.ColorToken.background(for: colorScheme))
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: IClosetTheme.Spacing.sm) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(IClosetTheme.ColorToken.error)
            Text(message)
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
            Spacer(minLength: IClosetTheme.Spacing.xs)
        }
        .padding(IClosetTheme.Spacing.md)
        .background(IClosetTheme.ColorToken.error.opacity(0.1), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.error.opacity(0.22))
        }
    }

    private var compactSelectedGarment: Binding<Garment?> {
        Binding {
            horizontalSizeClass == .regular ? nil : selectedGarment
        } set: { value in
            selectedGarment = value
        }
    }

    private var familyMembers: [FamilyMember] {
        sessionStore.bootstrap?.familyMembers ?? []
    }

    private var storageNodes: [StorageNode] {
        sessionStore.bootstrap?.storageNodes ?? []
    }

    private var selectedStorageNode: StorageNode? {
        guard let selectedStorageNodeID else { return nil }
        return storageNodes.first { $0.id == selectedStorageNodeID }
    }

    private var summaryText: String {
        if isLoading {
            return "正在同步衣物结果..."
        }
        let activeCount = activeFilterCount
        if activeCount == 0 {
            return "共 \(total) 件衣物"
        }
        return "共 \(total) 件衣物 · \(activeCount) 个筛选"
    }

    private var resultSubtitle: String {
        isLoading ? "正在加载最新结果" : summaryText
    }

    private var dashboardSubtitle: String {
        if let household = sessionStore.bootstrap?.household?.name, !household.isEmpty {
            return "\(household) · 家庭衣物调度"
        }
        return "家庭衣物调度"
    }

    private var syncStatusTitle: String {
        sessionStore.bootstrap?.serverVersion == nil ? "本地缓存" : "云端同步"
    }

    private var syncStatusStyle: IClosetStatusStyle {
        sessionStore.bootstrap?.serverVersion == nil ? .warning : .success
    }

    private var activeFilterCount: Int {
        var count = 0
        if !query.keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
        if query.ownerId != nil { count += 1 }
        if query.categoryKey != nil { count += 1 }
        if !query.seasonKeys.isEmpty { count += 1 }
        if query.state != nil { count += 1 }
        if query.fitStatus != nil { count += 1 }
        if query.storageNodeId != nil { count += 1 }
        return count
    }

    private var activeFilterChips: [FilterChipData] {
        var chips: [FilterChipData] = []
        let keyword = query.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !keyword.isEmpty {
            chips.append(.init(title: "关键词 \(keyword)", systemImage: "magnifyingglass", isSelected: true))
        }
        if let ownerId = query.ownerId, let member = familyMembers.first(where: { $0.id == ownerId }) {
            chips.append(.init(title: member.displayName, systemImage: "person", isSelected: true))
        }
        if let categoryKey = query.categoryKey {
            chips.append(.init(title: label(for: categoryKey, in: DefaultDictionaries.categories), systemImage: "tag", isSelected: true))
        }
        if let storageNodeId = query.storageNodeId, let node = storageNodes.first(where: { $0.id == storageNodeId }) {
            chips.append(.init(title: node.fullPath, systemImage: "archivebox", isSelected: true))
        }
        for season in query.seasonKeys.sorted() {
            chips.append(.init(title: label(for: season, in: DefaultDictionaries.seasons), systemImage: "leaf", isSelected: true))
        }
        if let state = query.state {
            chips.append(.init(title: state.label, systemImage: state.systemImageName, isSelected: true))
        }
        if let fitStatus = query.fitStatus {
            chips.append(.init(title: fitStatus.label, systemImage: "ruler", isSelected: true))
        }
        if chips.isEmpty {
            chips.append(.init(title: "全部衣物", systemImage: "square.grid.2x2", isSelected: false))
        }
        return chips
    }

    private var dashboardGarmentCount: Int {
        max(total, allKnownGarments.count)
    }

    private var toWashCount: Int {
        allKnownGarments.filter { $0.currentState == .toWash }.count
    }

    private var photoBackedCount: Int {
        allKnownGarments.filter { ($0.images ?? []).isEmpty == false }.count
    }

    private var hasInventoryData: Bool {
        dashboardGarmentCount > 0 || !storageNodes.isEmpty || !familyMembers.isEmpty
    }

    private var recentDashboardGarments: [Garment] {
        Array(allKnownGarments.sorted { $0.updatedAt > $1.updatedAt }.prefix(3))
    }

    private var allKnownGarments: [Garment] {
        var byId: [String: Garment] = [:]
        for garment in sessionStore.bootstrap?.recentGarments ?? [] {
            byId[garment.id] = garment
        }
        for garment in results {
            byId[garment.id] = garment
        }
        return Array(byId.values)
    }

    private func metricColumns(isRegular: Bool) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: IClosetTheme.Spacing.sm), count: isRegular ? 2 : 2)
    }

    private func label(for id: String, in entries: [DictionaryFallbackEntry]) -> String {
        entries.first { $0.id == id }?.label ?? id
    }

    private func clearFilters() {
        query.clear()
        selectedStorageNodeID = nil
    }

    private func openStorageLocation(_ storageNodeID: String) {
        selectedStorageNodeID = storageNodeID
        selectedGarment = nil
        if horizontalSizeClass != .regular {
            storageRoute = StorageRoute(id: storageNodeID)
        }
    }

    private func initialUploadPhotos(for garment: Garment) -> [GarmentPhotoDraft] {
        guard selectedGarment?.id == garment.id else { return [] }
        return pendingDetailUploadPhotos
    }

    private func loadCachedSnapshot() {
        guard results.isEmpty, let cachedGarments = sessionStore.bootstrap?.recentGarments, !cachedGarments.isEmpty else {
            return
        }
        results = cachedGarments
        total = cachedGarments.count
    }

    private func scheduleSearch(delayNanoseconds: UInt64 = 350_000_000) {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled else { return }
            await search()
        }
    }

    private func search() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await apiClient.searchGarments(query: query, accessToken: accessToken)
            results = response.garments
            total = response.total
            if let selectedGarment, !response.garments.contains(where: { $0.id == selectedGarment.id }) {
                self.selectedGarment = nil
            }
        } catch {
            errorMessage = "暂时无法加载搜索结果，请检查连接后重试。"
        }
    }
}

private struct FilterChipData: Identifiable {
    let id = UUID()
    let title: String
    let systemImage: String
    let isSelected: Bool
}

private struct IClosetSurface<Content: View>: View {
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

private struct StorageRoute: Identifiable, Hashable {
    let id: String
}
