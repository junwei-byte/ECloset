import SwiftUI

struct SystemStatusView: View {
    enum LoadState: Equatable {
        case idle
        case loading
        case healthy(HealthStatus)
        case failed(String)
    }

    private let apiClient: APIClient
    @State private var loadState: LoadState = .idle

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Wardrobe foundation")
                        .font(.title2.weight(.semibold))
                    Text("Check the local service before adding household wardrobe workflows.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                statusPanel

                Button {
                    Task { await checkConnection() }
                } label: {
                    Label("Check Connection", systemImage: "checkmark.circle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(loadState == .loading)
                .accessibilityIdentifier("checkConnectionButton")
            }
            .padding(24)
            .frame(maxWidth: 960, alignment: .leading)
        }
        .background(Color(red: 0.969, green: 0.973, blue: 0.965))
        .navigationTitle("System")
    }

    @ViewBuilder
    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Sample household data", systemImage: "archivebox")
                .font(.headline)

            switch loadState {
            case .idle:
                statusRow(symbol: "exclamationmark.triangle", title: "Not checked", detail: "Run a connection check.")
            case .loading:
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Checking service")
                }
                .frame(minHeight: 32, alignment: .leading)
            case .healthy(let status):
                statusRow(symbol: "checkmark.circle", title: "Service available", detail: "Request \(status.requestId)")
            case .failed(let message):
                statusRow(symbol: "exclamationmark.triangle", title: "Cannot reach the ECloset service", detail: message)
            }
        }
        .padding(16)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(red: 0.847, green: 0.871, blue: 0.847))
        }
    }

    private func statusRow(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(symbol == "checkmark.circle" ? .green : .orange)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 40, alignment: .leading)
    }

    @MainActor
    private func checkConnection() async {
        loadState = .loading
        do {
            loadState = .healthy(try await apiClient.health())
        } catch {
            loadState = .failed("Check the local server and try again.")
        }
    }
}

#Preview {
    NavigationStack {
        SystemStatusView(apiClient: .preview)
    }
}
