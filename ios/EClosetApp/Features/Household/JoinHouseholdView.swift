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
                TextField("邀请码", text: $code)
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
                Button("加入家庭衣橱") {
                    Task { await submit() }
                }
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            }
        }
        .navigationTitle("加入家庭衣橱")
    }

    private func submit() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            let bootstrap = try await apiClient.joinHousehold(code: code, accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
        } catch {
            errorMessage = "邀请码已过期，请联系管理员获取新的邀请码。"
        }
    }
}
