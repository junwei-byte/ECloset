import SwiftUI

struct GarmentDetailView: View {
    let garment: Garment
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isShowingEdit = false
    @State private var isShowingArchiveConfirmation = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.secondary.opacity(0.12))
                        Image(systemName: "tshirt")
                            .font(.system(size: 44))
                            .foregroundStyle(.secondary)
                    }
                    .frame(height: 160)

                    Text(garment.name)
                        .font(.title3.weight(.semibold))
                    Text(garment.storageFullPath)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Attributes") {
                DetailRow(label: "Owner", value: garment.ownerDisplayName)
                DetailRow(label: "Category", value: label(for: garment.categoryKey, in: DefaultDictionaries.categories))
                DetailRow(label: "Seasons", value: garment.seasonKeys.map { label(for: $0, in: DefaultDictionaries.seasons) }.joined(separator: ", "))
                DetailRow(label: "Size note", value: garment.sizeNote?.isEmpty == false ? garment.sizeNote! : "Not set")
                DetailRow(label: "Fit", value: garment.fitStatus.label)
                DetailRow(label: "State", value: garment.currentState.label)
                DetailRow(label: "Storage path", value: garment.storageFullPath)
            }

            Section("Actions") {
                Button("Edit", systemImage: "pencil") {
                    isShowingEdit = true
                }
                Button("Add Photo", systemImage: "camera") {}
                    .disabled(true)
                Button("Archive Garment", systemImage: "archivebox", role: .destructive) {
                    isShowingArchiveConfirmation = true
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Garment")
        .sheet(isPresented: $isShowingEdit) {
            NavigationStack {
                GarmentFormView(
                    mode: .edit(garment),
                    preselectedStorageNodeId: nil,
                    apiClient: apiClient,
                    sessionStore: sessionStore
                ) { _ in
                    onChanged()
                    dismiss()
                }
            }
        }
        .confirmationDialog("Archive Garment", isPresented: $isShowingArchiveConfirmation, titleVisibility: .visible) {
            Button("Archive Garment", role: .destructive) {
                Task { await archive() }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func archive() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            _ = try await apiClient.archiveGarment(id: garment.id, accessToken: accessToken)
            onChanged()
            dismiss()
        } catch {
            errorMessage = "Could not archive. Check the connection and try again."
        }
    }
}

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
            Spacer(minLength: 16)
            Text(value)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(.secondary)
        }
    }
}

private func label(for id: String, in entries: [DictionaryFallbackEntry]) -> String {
    entries.first { $0.id == id }?.label ?? id
}
