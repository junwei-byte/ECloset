import SwiftUI

struct GarmentsRecentListView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore

    @State private var garments: [Garment] = []
    @State private var isShowingForm = false
    @State private var selectedGarment: Garment?
    @State private var errorMessage: String?

    var body: some View {
        List {
            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section {
                if garments.isEmpty {
                    ContentUnavailableView("No garments yet", systemImage: "tshirt", description: Text("Add garments with owner, season, fit, state, and storage location."))
                } else {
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
        .navigationTitle("Garments")
        .toolbar {
            Button("Add Garment", systemImage: "plus") {
                isShowingForm = true
            }
        }
        .sheet(isPresented: $isShowingForm) {
            NavigationStack {
                GarmentFormView(
                    mode: .create,
                    preselectedStorageNodeId: nil,
                    apiClient: apiClient,
                    sessionStore: sessionStore
                ) { garment in
                    selectedGarment = garment
                    Task { await load() }
                }
            }
        }
        .sheet(item: $selectedGarment) { garment in
            NavigationStack {
                GarmentDetailView(garment: garment, apiClient: apiClient, sessionStore: sessionStore) {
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

    private func load() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        loadCachedSnapshot()
        do {
            let bootstrap = try await apiClient.bootstrap(accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
            garments = bootstrap.recentGarments
            errorMessage = nil
        } catch {
            errorMessage = "Could not load garments. Check the connection and try again."
        }
    }

    private func loadCachedSnapshot() {
        guard garments.isEmpty, let cachedGarments = sessionStore.bootstrap?.recentGarments, !cachedGarments.isEmpty else {
            return
        }
        garments = cachedGarments
    }
}

private struct GarmentRow: View {
    let garment: Garment

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "tshirt")
                .frame(width: 56, height: 56)
                .background(Color.secondary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 4) {
                Text(garment.name)
                    .foregroundStyle(.primary)
                Text(garment.ownerDisplayName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(garment.storageFullPath)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text("\(garment.fitStatus.label) · \(garment.currentState.label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
}
