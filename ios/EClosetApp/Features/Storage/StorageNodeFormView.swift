import SwiftUI

struct StorageNodeFormView: View {
    enum Mode {
        case create(parentId: String?)
        case rename(StorageNode)

        var title: String {
            switch self {
            case .create: "Add Storage Location"
            case .rename: "Rename Location"
            }
        }
    }

    let mode: Mode
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var errorMessage: String?
    @State private var isSaving = false

    init(mode: Mode, apiClient: APIClient, sessionStore: SessionStore, onSaved: @escaping () -> Void) {
        self.mode = mode
        self.apiClient = apiClient
        self.sessionStore = sessionStore
        self.onSaved = onSaved
        switch mode {
        case .create:
            _name = State(initialValue: "")
        case .rename(let node):
            _name = State(initialValue: node.name)
        }
    }

    var body: some View {
        Form {
            Section {
                TextField("Location name", text: $name)
                    .textInputAutocapitalization(.words)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle(mode.title)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    Task { await save() }
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            }
        }
    }

    private func save() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            switch mode {
            case .create(let parentId):
                _ = try await apiClient.createStorageNode(
                    CreateStorageNodeRequest(parentId: parentId, name: name, sortOrder: nil),
                    accessToken: accessToken
                )
            case .rename(let node):
                _ = try await apiClient.updateStorageNode(
                    id: node.id,
                    request: UpdateStorageNodeRequest(name: name, sortOrder: nil),
                    accessToken: accessToken
                )
            }
            onSaved()
            dismiss()
        } catch {
            errorMessage = "Could not save. Check the connection and try again."
        }
    }
}
