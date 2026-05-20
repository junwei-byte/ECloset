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
                        Text("Loading history")
                            .foregroundStyle(.secondary)
                    }
                } else if history.isEmpty {
                    ContentUnavailableView {
                        Label("No state history yet", systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text("State changes will appear here after this garment is updated.")
                    }
                } else {
                    ForEach(history) { event in
                        GarmentStateHistoryRowView(history: event)
                    }
                }
            }
        }
        .navigationTitle("State History")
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
            errorMessage = "Could not load state history. Check the connection and try again."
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
                    Text("Add a note for this state change, or skip it.")
                        .foregroundStyle(.secondary)
                    TextField("Optional note", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Update State")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    Button("Skip Note") {
                        dismiss()
                        onSkip()
                    }
                    Button("Update State") {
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
                    Text("by \(actorDisplayName)")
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
            return "\(previousState.label) -> \(history.newState.label)"
        }
        return "Created as \(history.newState.label)"
    }

    private var actorDisplayName: String {
        let trimmed = history.actorDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown user" : trimmed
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
