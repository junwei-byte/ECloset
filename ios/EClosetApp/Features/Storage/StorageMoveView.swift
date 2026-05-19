import SwiftUI

struct StorageMoveView: View {
    let node: StorageNode
    let nodes: [StorageNode]
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onMoved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var targetParentId: String?
    @State private var errorMessage: String?
    @State private var isSaving = false

    var body: some View {
        Form {
            Section {
                Picker("Parent", selection: $targetParentId) {
                    Text("Top Level").tag(String?.none)
                    ForEach(selectableTargets) { target in
                        Text(target.fullPath).tag(Optional(target.id))
                    }
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Move Location")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    Task { await save() }
                }
                .disabled(isSaving)
            }
        }
    }

    private var selectableTargets: [StorageNode] {
        let excluded = descendantIDs(of: node).union([node.id])
        return nodes.filter { !excluded.contains($0.id) }
    }

    private func save() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            _ = try await apiClient.moveStorageNode(
                id: node.id,
                request: MoveStorageNodeRequest(parentId: targetParentId, sortOrder: nil),
                accessToken: accessToken
            )
            onMoved()
            dismiss()
        } catch {
            errorMessage = "Could not move. Check the connection and try again."
        }
    }

    private func descendantIDs(of root: StorageNode) -> Set<String> {
        var result = Set<String>()
        var frontier = [root.id]
        while let parentId = frontier.popLast() {
            let children = nodes.filter { $0.parentId == parentId }
            for child in children {
                result.insert(child.id)
                frontier.append(child.id)
            }
        }
        return result
    }
}
