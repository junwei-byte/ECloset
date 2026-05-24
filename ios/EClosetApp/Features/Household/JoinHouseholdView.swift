import SwiftUI

struct JoinHouseholdView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    @State private var code = ""
    @State private var errorMessage: String?
    @State private var isSaving = false

    var body: some View {
        Form {
            Section {
                TextField("Invite code", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button("Join Household") {
                    Task { await submit() }
                }
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            }
        }
        .navigationTitle("Join Household")
    }

    private func submit() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            let bootstrap = try await apiClient.joinHousehold(code: code, accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
        } catch {
            errorMessage = "This invite code has expired. Ask an Admin for a new code."
        }
    }
}
