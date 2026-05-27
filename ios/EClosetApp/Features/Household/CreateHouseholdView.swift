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
                TextField("家庭名称", text: $name)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button("创建家庭衣橱") {
                    Task { await submit() }
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            }
        }
        .navigationTitle("创建家庭衣橱")
    }

    private func submit() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            let bootstrap = try await apiClient.createHousehold(name: name, accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
        } catch {
            errorMessage = "暂时无法保存，请检查连接后重试。"
        }
    }
}
