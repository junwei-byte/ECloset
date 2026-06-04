import SwiftUI

struct GarmentStateHistoryView: View {
    let garmentId: String
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore

    @State private var history: [GarmentStateHistory] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            Section {
                if isLoading && history.isEmpty {
                    HStack {
                        ProgressView()
                        Text("正在加载历史")
                            .foregroundStyle(.secondary)
                    }
                } else if history.isEmpty {
                    ContentUnavailableView {
                        Label("还没有状态历史", systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text("更新衣物状态后，历史记录会显示在这里。")
                    }
                } else {
                    ForEach(history) { event in
                        GarmentStateHistoryRowView(history: event)
                    }
                }
            }
        }
        .navigationTitle("状态历史")
        .task {
            await loadHistory()
        }
        .refreshable {
            await loadHistory()
        }
    }

    private func loadHistory() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await apiClient.listGarmentStateHistory(
                garmentId: garmentId,
                limit: 100,
                offset: 0,
                accessToken: accessToken
            )
            history = response.history
        } catch {
            errorMessage = "暂时无法加载状态历史，请检查连接后重试。"
        }
    }
}

struct StateTransitionNoteSheet: View {
    let targetState: GarmentLifecycleState
    @Binding var note: String
    let onUpdate: (String) -> Void
    let onSkip: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(targetState.label)
                        .font(.headline)
                    Text("可以为这次状态变化添加备注，也可以跳过。")
                        .foregroundStyle(.secondary)
                    TextField("可选备注", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("更新状态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    Button("跳过备注") {
                        dismiss()
                        onSkip()
                    }
                    Button("更新") {
                        dismiss()
                        onUpdate(note)
                    }
                }
            }
        }
    }
}

struct GarmentStateHistoryRowView: View {
    let history: GarmentStateHistory

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: history.newState.systemImageName)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                    Text("由 \(actorDisplayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(relativeTime)
                        .font(.caption)
                    Text(absoluteTime)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if let note = history.note, !note.isEmpty {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var title: String {
        if let previousState = history.previousState {
            return "\(previousState.label) → \(history.newState.label)"
        }
        return "创建为 \(history.newState.label)"
    }

    private var actorDisplayName: String {
        let trimmed = history.actorDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未知用户" : trimmed
    }

    private var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: history.changedAt, relativeTo: Date())
    }

    private var absoluteTime: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: history.changedAt)
    }
}

extension GarmentLifecycleState {
    var systemImageName: String {
        switch self {
        case .inCloset: "archivebox"
        case .toWash: "washer"
        case .lentOut: "arrowshape.turn.up.right"
        case .declutterCandidate: "tray.and.arrow.up"
        }
    }
}
