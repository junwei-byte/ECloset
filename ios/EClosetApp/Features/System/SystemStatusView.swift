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
    @Environment(\.colorScheme) private var colorScheme

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("iCloset 同步")
                        .font(.title2.weight(.semibold))
                    Text("检查本地服务状态，确认家庭衣物数据可以同步。")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                statusPanel

                Button {
                    Task { await checkConnection() }
                } label: {
                    Label("检查连接", systemImage: "checkmark.circle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(loadState == .loading)
                .accessibilityIdentifier("checkConnectionButton")
            }
            .padding(24)
            .frame(maxWidth: 960, alignment: .leading)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
        .navigationTitle("同步")
    }

    @ViewBuilder
    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("家庭衣物数据", systemImage: "archivebox")
                .font(.headline)

            switch loadState {
            case .idle:
                statusRow(symbol: "exclamationmark.triangle", title: "未检查", detail: "运行一次连接检查。")
            case .loading:
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在检查服务")
                }
                .frame(minHeight: 32, alignment: .leading)
            case .healthy(let status):
                statusRow(symbol: "checkmark.circle", title: "服务可用", detail: "请求 \(status.requestId)")
            case .failed(let message):
                statusRow(symbol: "exclamationmark.triangle", title: "暂时无法连接 iCloset 服务", detail: message)
            }
        }
        .padding(16)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme))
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
            loadState = .failed("请检查本地服务后重试。")
        }
    }
}

#Preview {
    NavigationStack {
        SystemStatusView(apiClient: .preview)
    }
}
