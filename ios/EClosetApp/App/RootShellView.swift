import SwiftUI

struct RootShellView: View {
    enum Section: String, CaseIterable, Identifiable {
        case search = "总览"
        case review = "整理"
        case storage = "收纳"
        case garments = "衣物"
        case members = "家庭成员"
        case system = "同步"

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
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedSection: Section? = .search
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
                    .navigationTitle("iCloset")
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
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(IClosetTheme.ColorToken.background(for: colorScheme))
                .navigationTitle("iCloset")
                .navigationDestination(for: Section.self) { section in
                    detail(for: section)
                }
            }
        }
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.lg) {
                VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
                    Text("iCloset")
                        .font(IClosetTheme.Typography.display)
                        .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                    Text(householdSummary)
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                }

                HStack(spacing: IClosetTheme.Spacing.xs) {
                    IClosetChip("家庭私有", systemImage: "lock.shield", isSelected: true)
                    IClosetChip("云端同步", systemImage: "icloud")
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: IClosetTheme.Spacing.xs) {
                    IClosetMetricCard(title: "衣物", value: "\(sessionStore.bootstrap?.recentGarments.count ?? 0)", systemImage: "tshirt", detail: "最近记录", status: .success)
                    IClosetMetricCard(title: "收纳", value: "\(sessionStore.bootstrap?.storageNodes.count ?? 0)", systemImage: "archivebox", detail: "树形位置", status: .info)
                    IClosetMetricCard(title: "成员", value: "\(sessionStore.bootstrap?.familyMembers?.count ?? 0)", systemImage: "person.2", detail: "家庭成员", status: .neutral)
                    IClosetMetricCard(title: "状态", value: syncStatusValue, systemImage: "arrow.triangle.2.circlepath", detail: "服务同步", status: .warning)
                }

                sidebarGroup("衣物管理", sections: [.search, .review, .storage, .garments])
                sidebarGroup("家庭", sections: [.members, .system])

                IClosetButton("添加衣物", systemImage: "plus") {
                    selectedSection = .garments
                }
                .accessibilityLabel("添加衣物")
            }
            .padding(IClosetTheme.Spacing.lg)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }

    private var householdSummary: String {
        if let householdName = sessionStore.bootstrap?.household?.name, !householdName.isEmpty {
            return "\(householdName) · 家庭衣物调度"
        }
        return "家庭衣物调度"
    }

    private var syncStatusValue: String {
        sessionStore.bootstrap?.serverVersion == nil ? "本地" : "在线"
    }

    private func sidebarGroup(_ title: String, sections: [Section]) -> some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            Text(title)
                .font(IClosetTheme.Typography.caption)
                .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                .padding(.horizontal, IClosetTheme.Spacing.xs)

            VStack(spacing: IClosetTheme.Spacing.xxs) {
                ForEach(sections) { section in
                    row(section)
                }
            }
        }
    }

    private func row(_ section: Section) -> some View {
        Button {
            selectedSection = section
        } label: {
            HStack(spacing: IClosetTheme.Spacing.sm) {
                Image(systemName: section.symbol)
                    .frame(width: IClosetTheme.IconSize.md)
                Text(section.rawValue)
                    .font(IClosetTheme.Typography.label)
                Spacer()
            }
            .frame(minHeight: 44)
            .padding(.horizontal, IClosetTheme.Spacing.sm)
            .foregroundStyle(selectedSection == section ? IClosetTheme.ColorToken.accentPrimary : IClosetTheme.ColorToken.primaryText(for: colorScheme))
            .background {
                if selectedSection == section {
                    IClosetGlassSurface(cornerRadius: IClosetTheme.Radius.md, prominence: .prominent, isInteractive: true) {
                        Color.clear
                    }
                } else {
                    RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                        .fill(Color.clear)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.rawValue)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selectedSection == section ? .isSelected : [])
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
