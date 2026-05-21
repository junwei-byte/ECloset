import SwiftUI

struct RootShellView: View {
    enum Section: String, CaseIterable, Identifiable {
        case search = "Search"
        case review = "整理"
        case storage = "Storage"
        case garments = "Garments"
        case members = "Members"
        case system = "System"

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .search: "magnifyingglass"
            case .review: "checklist"
            case .storage: "archivebox"
            case .garments: "tshirt"
            case .members: "person.2"
            case .system: "arrow.triangle.2.circlepath"
            }
        }
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedSection: Section? = .system
    @StateObject private var sessionStore: SessionStore
    private let apiClient: APIClient

    init(apiClient: APIClient) {
        self.apiClient = apiClient
        _sessionStore = StateObject(wrappedValue: SessionStore(apiClient: apiClient))
    }

    var body: some View {
        Group {
            switch sessionStore.route {
            case .checking:
                ProgressView()
            case .signedOut, .expired:
                SignInView(sessionStore: sessionStore)
            case .needsHouseholdOnboarding:
                HouseholdOnboardingView(apiClient: apiClient, sessionStore: sessionStore)
            case .householdReady:
                signedInShell
            }
        }
        .task {
            await sessionStore.restore()
        }
    }

    @ViewBuilder
    private var signedInShell: some View {
        if horizontalSizeClass == .regular {
            NavigationSplitView {
                sidebar
                    .navigationTitle("ECloset")
                    .navigationSplitViewColumnWidth(min: 280, ideal: 340)
            } detail: {
                detail(for: selectedSection ?? .system)
            }
        } else {
            NavigationStack {
                List(Section.allCases) { section in
                    NavigationLink(value: section) {
                        Label(section.rawValue, systemImage: section.symbol)
                    }
                }
                .navigationTitle("ECloset")
                .navigationDestination(for: Section.self) { section in
                    detail(for: section)
                }
            }
        }
    }

    private var sidebar: some View {
        List(selection: $selectedSection) {
            SwiftUI.Section("Inventory") {
                row(.search)
                row(.review)
                row(.storage)
                row(.garments)
            }
            SwiftUI.Section("Household") {
                row(.members)
            }
            SwiftUI.Section("System") {
                row(.system)
            }
        }
    }

    private func row(_ section: Section) -> some View {
        Label(section.rawValue, systemImage: section.symbol)
            .tag(section)
    }

    @ViewBuilder
    private func detail(for section: Section) -> some View {
        switch section {
        case .search:
            InventorySearchView(apiClient: apiClient, sessionStore: sessionStore)
        case .review:
            ReviewRootView(apiClient: apiClient, sessionStore: sessionStore)
        case .system:
            HouseholdReadyView(apiClient: apiClient, sessionStore: sessionStore)
        case .members:
            FamilyMemberListView(
                apiClient: apiClient,
                sessionStore: sessionStore,
                canManageMembers: sessionStore.bootstrap?.permissions?.canManageMembers ?? false
            )
        case .storage:
            StorageRootView(apiClient: apiClient, sessionStore: sessionStore)
        case .garments:
            GarmentsRecentListView(apiClient: apiClient, sessionStore: sessionStore)
        }
    }
}

private struct PlaceholderModuleView: View {
    let section: RootShellView.Section

    var body: some View {
        ContentUnavailableView {
            Label(section.rawValue, systemImage: section.symbol)
        } description: {
            Text("Household inventory appears here when data is available.")
        }
        .navigationTitle(section.rawValue)
    }
}

#Preview {
    RootShellView(apiClient: .preview)
}
