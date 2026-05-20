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
    @State private var activeSheet: StorageSheet?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingDeleteConfirmation = false
    @State private var showingBlockedDelete = false
    @State private var didApplyInitialSelection = false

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
        .navigationTitle("Storage")
        .toolbar {
            Button("Add Storage Location", systemImage: "plus") {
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
                GarmentDetailView(garment: garment, apiClient: apiClient, sessionStore: sessionStore) {
                    Task { await refreshSelectedNodeDirectGarments() }
                }
            }
        }
        .confirmationDialog("Delete Location", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete Location", role: .destructive) {
                Task { await archiveSelectedNode() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Cannot Delete Location", isPresented: $showingBlockedDelete) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Move or archive active garments in this location and its child locations before deleting it.")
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
                        Label("Storage", systemImage: "archivebox")
                    } description: {
                        Text("No storage locations yet.")
                    } actions: {
                        Button("Add Storage Location") {
                            activeSheet = .add(parentId: nil)
                        }
                    }
                }
            } else {
                Section("Locations") {
                    StorageTreeView(nodes: nodes, selectedNodeID: $selectedNodeID) { node in
                        Task { await loadDirectGarments(for: node) }
                    }
                    .frame(minHeight: 240)
                }

                if let selectedNode {
                    Section("Selected Location") {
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
        .refreshable {
            await load()
        }
    }

    private var regularLayout: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                storageColumnHeader("Locations")
                if nodes.isEmpty && !isLoading {
                    ContentUnavailableView {
                        Label("Storage", systemImage: "archivebox")
                    } description: {
                        Text("No storage locations yet.")
                    } actions: {
                        Button("Add Storage Location") {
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
                storageColumnHeader("Location Detail")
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
                    ContentUnavailableView("Select a location", systemImage: "archivebox", description: Text("Select a storage location or add a top-level location."))
                }
            }
            .frame(minWidth: 280, idealWidth: 360)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                storageColumnHeader("Direct Garments")
                directGarmentList
            }
            .frame(minWidth: 360, maxWidth: .infinity)
        }
        .background(Color(red: 0.969, green: 0.973, blue: 0.965))
    }

    private var directGarmentList: some View {
        List {
            if selectedNode == nil {
                ContentUnavailableView("Select a location", systemImage: "tshirt", description: Text("Direct garments for one location appear here."))
            } else if directGarments.isEmpty {
                Text("No direct garments")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(directGarments) { garment in
                    Button {
                        selectedGarmentForDetail = garment
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "tshirt")
                                .frame(width: 44, height: 44)
                                .background(Color.secondary.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(garment.name)
                                Text("\(garment.fitStatus.label) · \(garment.currentState.label)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.plain)
    }

    private var selectedNode: StorageNode? {
        guard let selectedNodeID else { return nil }
        return nodes.first { $0.id == selectedNodeID }
    }

    private func storageColumnHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background)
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
                sessionStore: sessionStore
            ) { _ in
                Task { await load() }
            }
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
            errorMessage = "Could not load storage locations. Check the connection and try again."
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
