import SwiftUI

struct CreateHouseholdView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    @State private var name = ""
    @State private var errorMessage: String?
    @State private var isSaving = false

    var body: some View {
        Form {
            Section {
                TextField("Household name", text: $name)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button("Create Household") {
                    Task { await submit() }
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            }
        }
        .navigationTitle("Create Household")
    }

    private func submit() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            let bootstrap = try await apiClient.createHousehold(name: name, accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
        } catch {
            errorMessage = "Could not save. Check the connection and try again."
        }
    }
}
