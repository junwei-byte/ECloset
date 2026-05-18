import SwiftUI

struct HouseholdOnboardingView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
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
            .navigationTitle("Create or join a household")
        }
    }

    private var choiceView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Create or join a household")
                .font(.largeTitle.bold())
            Text("Household access is required before shared wardrobe data appears.")
                .foregroundStyle(.secondary)
            Button("Create Household") {
                mode = .create
            }
            .buttonStyle(.borderedProminent)
            Button("Join Household") {
                mode = .join
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: 520, alignment: .leading)
    }
}

#Preview {
    HouseholdOnboardingView(apiClient: .preview, sessionStore: SessionStore(apiClient: .preview, keychain: .inMemory))
}
