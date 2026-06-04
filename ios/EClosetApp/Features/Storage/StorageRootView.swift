import SwiftUI

struct StorageRootView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let initialSelectedNodeID: String?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var nodes: [StorageNode] = []
    @State private var selectedNodeID: String?
    @State private var directGarments: [Garment] = []
    @State private var selectedGarmentForDetail: Garment?
    @State private var pendingDetailUploadPhotos: [GarmentPhotoDraft] = []
    @State private var activeSheet: StorageSheet?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingDeleteConfirmation = false
    @State private var showingBlockedDelete = false
    @State private var didApplyInitialSelection = false
    @Environment(\.colorScheme) private var colorScheme

    init(apiClient: APIClient, sessionStore: SessionStore, initialSelectedNodeID: String? = nil) {
        self.apiClient = apiClient
        self.sessionStore = sessionStore
        self.initialSelectedNodeID = initialSelectedNodeID
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .navigationTitle("收纳")
        .toolbar {
            Button("添加位置", systemImage: "plus") {
                activeSheet = .add(parentId: nil)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            NavigationStack {
                sheetView(sheet)
            }
        }
        .sheet(item: $selectedGarmentForDetail) { garment in
            NavigationStack {
                GarmentDetailView(
                    garment: garment,
                    apiClient: apiClient,
                    sessionStore: sessionStore,
                    initialUploadPhotos: initialUploadPhotos(for: garment)
                ) {
                    pendingDetailUploadPhotos = []
                    Task { await refreshSelectedNodeDirectGarments() }
                }
            }
        }
        .confirmationDialog("删除位置", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("删除位置", role: .destructive) {
                Task { await archiveSelectedNode() }
            }
            Button("取消", role: .cancel) {}
        }
        .alert("无法删除位置", isPresented: $showingBlockedDelete) {
            Button("好", role: .cancel) {}
        } message: {
            Text("请先移动或归档这个位置及其子位置中的活跃衣物。")
        }
        .onAppear {
            loadCachedSnapshot()
        }
        .task {
            await load()
        }
    }

    private var compactLayout: some View {
        List {
            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            if nodes.isEmpty && !isLoading {
                Section {
                    ContentUnavailableView {
                        Label("收纳", systemImage: "archivebox")
                    } description: {
                        Text("还没有收纳位置。")
                    } actions: {
                        Button("添加位置") {
                            activeSheet = .add(parentId: nil)
                        }
                    }
                }
            } else {
                Section("位置") {
                    StorageTreeView(nodes: nodes, selectedNodeID: $selectedNodeID) { node in
                        Task { await loadDirectGarments(for: node) }
                    }
                    .frame(minHeight: 240)
                }

                if let selectedNode {
                    Section("选中位置") {
                        StorageNodeDetailView(
                            node: selectedNode,
                            childLocations: childLocations(for: selectedNode),
                            directGarments: directGarments,
                            onAddGarment: { activeSheet = .addGarment(storageNodeId: selectedNode.id) },
                            onAddChild: { activeSheet = .add(parentId: selectedNode.id) },
                            onRename: { activeSheet = .rename(selectedNode) },
                            onMove: { activeSheet = .move(selectedNode) },
                            onDelete: { showingDeleteConfirmation = true },
                            onOpenGarment: { selectedGarmentForDetail = $0 }
                        )
                        .frame(minHeight: 360)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
        .refreshable {
            await load()
        }
    }

    private var regularLayout: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                storageColumnHeader("收纳树", subtitle: "\(nodes.count) 个位置")
                if nodes.isEmpty && !isLoading {
                    ContentUnavailableView {
                        Label("收纳", systemImage: "archivebox")
                    } description: {
                        Text("还没有收纳位置。")
                    } actions: {
                        Button("添加位置") {
                            activeSheet = .add(parentId: nil)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    StorageTreeView(nodes: nodes, selectedNodeID: $selectedNodeID) { node in
                        Task { await loadDirectGarments(for: node) }
                    }
                }
            }
            .frame(minWidth: 280, idealWidth: 320, maxWidth: 380)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                storageColumnHeader("位置详情", subtitle: selectedNode?.fullPath ?? "选择一个收纳位置")
                if let selectedNode {
                    StorageNodeDetailView(
                        node: selectedNode,
                        childLocations: childLocations(for: selectedNode),
                        directGarments: [],
                        onAddGarment: { activeSheet = .addGarment(storageNodeId: selectedNode.id) },
                        onAddChild: { activeSheet = .add(parentId: selectedNode.id) },
                        onRename: { activeSheet = .rename(selectedNode) },
                        onMove: { activeSheet = .move(selectedNode) },
                        onDelete: { showingDeleteConfirmation = true }
                    )
                } else {
                    ContentUnavailableView("选择位置", systemImage: "archivebox", description: Text("选择一个收纳位置，或添加顶层位置。"))
                }
            }
            .frame(minWidth: 280, idealWidth: 360)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                storageColumnHeader("直属衣物", subtitle: selectedNode == nil ? "选择位置后显示" : "\(directGarments.count) 件")
                directGarmentList
            }
            .frame(minWidth: 360, maxWidth: .infinity)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }

    private var directGarmentList: some View {
        List {
            if selectedNode == nil {
                ContentUnavailableView("选择位置", systemImage: "tshirt", description: Text("这里会显示某个位置的直属衣物。"))
            } else if directGarments.isEmpty {
                Text("这里还没有直属衣物")
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            } else {
                ForEach(directGarments) { garment in
                    Button {
                        selectedGarmentForDetail = garment
                    } label: {
                        HStack(spacing: IClosetTheme.Spacing.sm) {
                            Image(systemName: "tshirt")
                                .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                                .frame(width: 48, height: 48)
                                .background(IClosetTheme.ColorToken.surfaceMuted, in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous))
                            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                                Text(garment.name)
                                    .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                                Text("\(garment.fitStatus.label) · \(garment.currentState.label)")
                                    .font(IClosetTheme.Typography.caption)
                                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                            }
                            Spacer(minLength: IClosetTheme.Spacing.xs)
                        }
                        .frame(minHeight: 56)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }

    private var selectedNode: StorageNode? {
        guard let selectedNodeID else { return nil }
        return nodes.first { $0.id == selectedNodeID }
    }

    private func storageColumnHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
            Text(title)
                .font(IClosetTheme.Typography.heading)
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
            Text(subtitle)
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                .lineLimit(1)
        }
            .padding(.horizontal, IClosetTheme.Spacing.md)
            .padding(.vertical, IClosetTheme.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(IClosetTheme.ColorToken.surface(for: colorScheme))
    }

    @ViewBuilder
    private func sheetView(_ sheet: StorageSheet) -> some View {
        switch sheet {
        case .add(let parentId):
            StorageNodeFormView(mode: .create(parentId: parentId), apiClient: apiClient, sessionStore: sessionStore) {
                Task { await load() }
            }
        case .rename(let node):
            StorageNodeFormView(mode: .rename(node), apiClient: apiClient, sessionStore: sessionStore) {
                Task { await load() }
            }
        case .move(let node):
            StorageMoveView(node: node, nodes: nodes, apiClient: apiClient, sessionStore: sessionStore) {
                Task { await load() }
            }
        case .addGarment(let storageNodeId):
            GarmentFormView(
                mode: .create,
                preselectedStorageNodeId: storageNodeId,
                apiClient: apiClient,
                sessionStore: sessionStore,
                onSavedWithPhotos: { garment, photos in
                    pendingDetailUploadPhotos = photos
                selectedGarmentForDetail = garment
                Task { await load() }
                }
            )
        }
    }

    private func childLocations(for node: StorageNode) -> [StorageNode] {
        nodes
            .filter { $0.parentId == node.id }
            .sorted { lhs, rhs in
                if lhs.sortOrder == rhs.sortOrder {
                    return lhs.createdAt < rhs.createdAt
                }
                return lhs.sortOrder < rhs.sortOrder
            }
    }

    private func load() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        loadCachedSnapshot()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let bootstrap = try await apiClient.bootstrap(accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
            nodes = bootstrap.storageNodes
            ensureSelectedNode()
            if let selectedNode {
                await loadDirectGarments(for: selectedNode)
            } else {
                directGarments = []
            }
        } catch {
            errorMessage = "暂时无法加载收纳位置，请检查连接后重试。"
        }
    }

    private func loadCachedSnapshot() {
        guard nodes.isEmpty, let cachedNodes = sessionStore.bootstrap?.storageNodes, !cachedNodes.isEmpty else {
            return
        }
        nodes = cachedNodes
        ensureSelectedNode()
    }

    private func loadDirectGarments(for node: StorageNode) async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            directGarments = try await apiClient.listStorageNodeGarments(id: node.id, accessToken: accessToken).garments
        } catch {
            directGarments = []
        }
    }

    private func refreshSelectedNodeDirectGarments() async {
        guard let selectedNode else { return }
        await loadDirectGarments(for: selectedNode)
    }

    private func initialUploadPhotos(for garment: Garment) -> [GarmentPhotoDraft] {
        guard selectedGarmentForDetail?.id == garment.id else { return [] }
        return pendingDetailUploadPhotos
    }

    private func ensureSelectedNode() {
        if !didApplyInitialSelection,
           let initialSelectedNodeID,
           nodes.contains(where: { $0.id == initialSelectedNodeID }) {
            selectedNodeID = initialSelectedNodeID
            didApplyInitialSelection = true
        }

        if let selectedNodeID, nodes.contains(where: { $0.id == selectedNodeID }) {
            return
        }

        selectedNodeID = nodes.first?.id
    }

    private func archiveSelectedNode() async {
        guard let accessToken = sessionStore.bearerToken(), let selectedNode else { return }
        do {
            _ = try await apiClient.archiveStorageNode(id: selectedNode.id, accessToken: accessToken)
            selectedNodeID = nil
            await load()
        } catch {
            showingBlockedDelete = true
        }
    }
}

private enum StorageSheet: Identifiable {
    case add(parentId: String?)
    case rename(StorageNode)
    case move(StorageNode)
    case addGarment(storageNodeId: String)

    var id: String {
        switch self {
        case .add(let parentId): "add-\(parentId ?? "root")"
        case .rename(let node): "rename-\(node.id)"
        case .move(let node): "move-\(node.id)"
        case .addGarment(let storageNodeId): "add-garment-\(storageNodeId)"
        }
    }
}
