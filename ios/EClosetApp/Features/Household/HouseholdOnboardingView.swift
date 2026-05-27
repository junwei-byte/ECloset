import SwiftUI

struct HouseholdOnboardingView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var mode: Mode = .choice

    enum Mode {
        case choice
        case create
        case join
    }

    var body: some View {
        NavigationStack {
            Group {
                switch mode {
                case .choice:
                    choiceView
                case .create:
                    CreateHouseholdView(apiClient: apiClient, sessionStore: sessionStore)
                case .join:
                    JoinHouseholdView(apiClient: apiClient, sessionStore: sessionStore)
                }
            }
            .navigationTitle("iCloset")
        }
    }

    private var choiceView: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.lg) {
            IClosetSectionHeader(
                title: "进入家庭衣橱",
                subtitle: "创建或加入家庭后，iCloset 会同步全家的衣物、状态和收纳位置。"
            )

            IClosetButton("创建家庭衣橱", systemImage: "plus") {
                mode = .create
            }

            IClosetButton("加入家庭衣橱", systemImage: "person.badge.plus", variant: .secondary) {
                mode = .join
            }
        }
        .padding(IClosetTheme.Spacing.lg)
        .frame(maxWidth: 520, alignment: .leading)
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }
}

#Preview {
    HouseholdOnboardingView(apiClient: .preview, sessionStore: SessionStore(apiClient: .preview, keychain: .inMemory))
}
