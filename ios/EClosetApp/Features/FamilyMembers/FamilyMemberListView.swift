import SwiftUI

struct FamilyMemberListView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let canManageMembers: Bool
    @State private var members: [FamilyMember] = []
    @State private var isShowingForm = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            if !canManageMembers {
                Section {
                    Text("Only an Admin can edit family member profiles.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                if members.isEmpty {
                    ContentUnavailableView("No family members yet", systemImage: "person.2", description: Text("Add clothing-owner profiles for the people whose clothes this household tracks."))
                } else {
                    ForEach(members) { member in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(member.displayName)
                            Text(member.birthMonthLabel)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Members")
        .toolbar {
            if canManageMembers {
                Button("Save Member") {
                    isShowingForm = true
                }
            }
        }
        .sheet(isPresented: $isShowingForm) {
            NavigationStack {
                FamilyMemberFormView(apiClient: apiClient, sessionStore: sessionStore) {
                    Task { await load() }
                }
            }
        }
        .task {
            await load()
        }
    }

    private func load() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            members = try await apiClient.listFamilyMembers(accessToken: accessToken)
        } catch {
            errorMessage = "Could not save. Check the connection and try again."
        }
    }
}

private extension FamilyMember {
    var birthMonthLabel: String {
        guard birthMonthKnown, let birthYear, let birthMonth else {
            return "Birth month unknown"
        }
        return "\(birthYear)-\(String(format: "%02d", birthMonth))"
    }
}
