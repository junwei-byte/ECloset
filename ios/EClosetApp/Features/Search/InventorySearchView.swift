import SwiftUI

struct InventorySearchView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var query = GarmentSearchQuery()
    @State private var results: [Garment] = []
    @State private var total = 0
    @State private var selectedGarment: Garment?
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
        .navigationTitle("Search")
        .searchable(text: $query.keyword, prompt: "Search garments")
        .toolbar {
            Button("Add Garment", systemImage: "plus") {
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
                .navigationTitle("Filters")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isShowingFilters = false }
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
                    sessionStore: sessionStore
                ) { garment in
                    selectedGarment = garment
                    scheduleSearch(delayNanoseconds: 0)
                }
            }
        }
        .sheet(item: compactSelectedGarment) { garment in
            NavigationStack {
                GarmentDetailView(garment: garment, apiClient: apiClient, sessionStore: sessionStore) {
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
        List {
            topStatusSection

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section {
                if results.isEmpty && !isLoading {
                    emptyState
                } else {
                    resultRows
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await search()
        }
    }

    private var regularLayout: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                columnHeader("Filters")
                GarmentSearchFilterView(
                    query: $query,
                    familyMembers: familyMembers,
                    storageNodes: storageNodes,
                    onClear: clearFilters
                )
            }
            .frame(minWidth: 280, idealWidth: 320, maxWidth: 380)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                columnHeader("Results")
                List {
                    topStatusSection
                    if let errorMessage {
                        Section {
                            Text(errorMessage)
                                .foregroundStyle(.red)
                        }
                    }
                    if results.isEmpty && !isLoading {
                        emptyState
                    } else {
                        resultRows
                    }
                }
                .listStyle(.plain)
                .refreshable {
                    await search()
                }
            }
            .frame(minWidth: 360, idealWidth: 440)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                columnHeader("Detail / Location")
                detailColumn
            }
            .frame(minWidth: 420, maxWidth: .infinity)
        }
        .background(Color(red: 0.969, green: 0.973, blue: 0.965))
    }

    @ViewBuilder
    private var topStatusSection: some View {
        Section {
            HStack {
                Button("Edit Filters", systemImage: "line.3.horizontal.decrease.circle") {
                    isShowingFilters = true
                }
                .disabled(horizontalSizeClass == .regular)

                Spacer()

                Text(summaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var resultRows: some View {
        ForEach(results) { garment in
            GarmentSearchResultRow(
                garment: garment,
                onOpenDetail: { selectedGarment = garment },
                onOpenStorage: {
                    openStorageLocation(garment.storageNodeId)
                }
            )
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No garments match these filters", systemImage: "magnifyingglass")
        } description: {
            Text("Adjust the search or clear filters to see more household garments.")
        } actions: {
            HStack(spacing: 16) {
                Button("Clear Filters", systemImage: "xmark.circle") {
                    clearFilters()
                }
                Button("Add Garment", systemImage: "plus") {
                    isShowingAddGarment = true
                }
            }
        }
    }

    @ViewBuilder
    private var detailColumn: some View {
        if let selectedGarment {
            NavigationStack {
                GarmentDetailView(garment: selectedGarment, apiClient: apiClient, sessionStore: sessionStore) {
                    scheduleSearch(delayNanoseconds: 0)
                }
            }
        } else if let selectedStorageNodeID, let selectedStorageNode {
            List {
                Section("Selected Location") {
                    Text(selectedStorageNode.fullPath)
                        .font(.headline)
                    Text("\(selectedStorageNode.directGarmentCount) direct garments · \(selectedStorageNode.subtreeGarmentCount) total garments")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Section {
                    NavigationLink {
                        StorageRootView(apiClient: apiClient, sessionStore: sessionStore, initialSelectedNodeID: selectedStorageNodeID)
                    } label: {
                        Label("Open Storage Location", systemImage: "archivebox")
                    }
                }
            }
            .listStyle(.insetGrouped)
        } else {
            ContentUnavailableView("Select a garment", systemImage: "tshirt", description: Text("Open a result or storage location from the list."))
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
            return "Loading..."
        }
        let activeCount = activeFilterCount
        if activeCount == 0 {
            return "\(total) garments"
        }
        return "\(total) garments · \(activeCount) filters"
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

    private func columnHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background)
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
            errorMessage = "Could not load search results. Check the connection and try again."
        }
    }
}

private struct StorageRoute: Identifiable, Hashable {
    let id: String
}
