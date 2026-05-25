import SwiftUI

struct HouseholdReadyView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    @State private var refreshState: BootstrapRefreshState = .idle

    var body: some View {
        List {
            Section("Household") {
                if let household = sessionStore.bootstrap?.household {
                    Text(household.name)
                    Text("Server version \(household.serverVersion)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Household data will appear after refresh.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Access") {
                Text(roleLabel)
                Text(refreshLabel)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button("Refresh") {
                    Task { await refresh() }
                }
                Button("Sign Out", role: .destructive) {
                    Task { await sessionStore.signOut() }
                }
            }
        }
        .navigationTitle("Household")
        .task {
            await refreshIfNeeded()
        }
    }

    private var roleLabel: String {
        switch sessionStore.bootstrap?.membership?.role {
        case .admin:
            "Role: Admin"
        case .member:
            "Role: Member"
        case nil:
            "Role unavailable"
        }
    }

    private var refreshLabel: String {
        switch refreshState {
        case .idle:
            "Server-confirmed data"
        case .refreshing:
            "Refreshing..."
        case let .refreshed(date):
            "Updated \(date.formatted(date: .omitted, time: .shortened))"
        case let .failed(message):
            message
        }
    }

    private func refreshIfNeeded() async {
        guard sessionStore.bootstrap == nil else { return }
        await refresh()
    }

    private func refresh() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        refreshState = .refreshing
        do {
            let bootstrap = try await apiClient.bootstrap(accessToken: accessToken)
            sessionStore.updateBootstrap(bootstrap)
            refreshState = .refreshed(.now)
        } catch {
            refreshState = .failed("Could not refresh. Cached data is still shown.")
        }
    }
}
