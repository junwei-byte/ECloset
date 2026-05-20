import PhotosUI
import SwiftUI

struct GarmentDetailView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var garment: Garment
    @State private var images: [GarmentImage] = []
    @State private var failedPhotos: [FailedGarmentPhoto] = []
    @State private var recentHistory: [GarmentStateHistory] = []
    @State private var historyTotal = 0
    @State private var historyHasMore = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isShowingEdit = false
    @State private var isShowingPhotoOptions = false
    @State private var isShowingPhotoLibrary = false
    @State private var isShowingCamera = false
    @State private var isShowingArchiveConfirmation = false
    @State private var isShowingStateNote = false
    @State private var isUploadingPhoto = false
    @State private var isTransitioningState = false
    @State private var pendingState: GarmentLifecycleState?
    @State private var transitionNote = ""
    @State private var errorMessage: String?
    @State private var successMessage: String?

    init(
        garment: Garment,
        apiClient: APIClient,
        sessionStore: SessionStore,
        onChanged: @escaping () -> Void
    ) {
        self.apiClient = apiClient
        self.sessionStore = sessionStore
        self.onChanged = onChanged
        _garment = State(initialValue: garment)
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    GarmentPhotoStripView(
                        images: images,
                        failedPhotos: failedPhotos,
                        isUploading: isUploadingPhoto,
                        onRetry: { failed in Task { await upload(failed) } },
                        onRemoveFailed: { failed in failedPhotos.removeAll { $0.id == failed.id } },
                        onArchive: { image in Task { await archiveImage(image) } }
                    )
                    .frame(minHeight: 128)

                    Text(garment.name)
                        .font(.title3.weight(.semibold))
                    Text(garment.storageFullPath)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Attributes") {
                DetailRow(label: "Owner", value: garment.ownerDisplayName)
                DetailRow(label: "Category", value: label(for: garment.categoryKey, in: DefaultDictionaries.categories))
                DetailRow(label: "Seasons", value: garment.seasonKeys.map { label(for: $0, in: DefaultDictionaries.seasons) }.joined(separator: ", "))
                DetailRow(label: "Size note", value: garment.sizeNote?.isEmpty == false ? garment.sizeNote! : "Not set")
                DetailRow(label: "Fit", value: garment.fitStatus.label)
                DetailRow(label: "State", value: garment.currentState.label)
                DetailRow(label: "Storage path", value: garment.storageFullPath)
            }

            stateWorkflowSection

            recentHistorySection

            Section("Actions") {
                Button("Edit", systemImage: "pencil") {
                    isShowingEdit = true
                }
                Button("Add Photo", systemImage: "camera") {
                    isShowingPhotoOptions = true
                }
                .disabled(images.count >= 5)
                if images.count >= 5 {
                    Text("A garment supports at most 5 active photos.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("Archive Garment", systemImage: "archivebox", role: .destructive) {
                    isShowingArchiveConfirmation = true
                }
            }

            if let successMessage {
                Section {
                    Text(successMessage)
                        .foregroundStyle(.green)
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Garment")
        .task {
            await loadImages()
            await loadRecentHistory()
        }
        .garmentPhotoPicker(isPresented: $isShowingPhotoLibrary, selectedItem: $selectedPhotoItem)
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task { await upload(item) }
        }
        .sheet(isPresented: $isShowingCamera) {
            CameraCaptureView { data in
                isShowingCamera = false
                Task { await upload(data: data, fileName: "camera-photo.jpg", mimeType: "image/jpeg") }
            } onCancel: {
                isShowingCamera = false
            }
        }
        .sheet(isPresented: $isShowingEdit) {
            NavigationStack {
                GarmentFormView(
                    mode: .edit(garment),
                    preselectedStorageNodeId: nil,
                    apiClient: apiClient,
                    sessionStore: sessionStore
                ) { updatedGarment in
                    garment = updatedGarment
                    onChanged()
                    dismiss()
                }
            }
        }
        .sheet(isPresented: $isShowingStateNote) {
            StateTransitionNoteSheet(
                targetState: pendingState ?? garment.currentState,
                note: $transitionNote,
                onUpdate: { note in
                    guard let pendingState else { return }
                    Task { await transition(to: pendingState, note: note) }
                },
                onSkip: {
                    guard let pendingState else { return }
                    Task { await transition(to: pendingState, note: nil) }
                }
            )
        }
        .confirmationDialog("Archive Garment", isPresented: $isShowingArchiveConfirmation, titleVisibility: .visible) {
            Button("Archive Garment", role: .destructive) {
                Task { await archive() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Add Photo", isPresented: $isShowingPhotoOptions, titleVisibility: .visible) {
            Button("Take Photo") {
                isShowingCamera = true
            }
            Button("Choose from Library") {
                isShowingPhotoLibrary = true
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var stateWorkflowSection: some View {
        Section("State Workflow") {
            ForEach(GarmentLifecycleState.allCases) { state in
                Button {
                    pendingState = state
                    transitionNote = ""
                    errorMessage = nil
                    successMessage = nil
                    isShowingStateNote = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: state.systemImageName)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.label)
                                .font(.body)
                            if state == garment.currentState {
                                Text("Current state")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if state == garment.currentState {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
                .disabled(state == garment.currentState || isTransitioningState)
            }

            if isTransitioningState {
                HStack {
                    ProgressView()
                    Text("Updating state")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var recentHistorySection: some View {
        Section("Recent State History") {
            if recentHistory.isEmpty {
                Text("No state history yet")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(recentHistory) { history in
                    StateHistoryRowView(history: history)
                }
                if historyHasMore {
                    Text("\(historyTotal) total state changes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func loadImages() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            images = try await apiClient.listGarmentImages(garmentId: garment.id, accessToken: accessToken).images
        } catch {
            images = []
        }
    }

    private func loadRecentHistory() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            let response = try await apiClient.listGarmentStateHistory(
                garmentId: garment.id,
                limit: 5,
                offset: 0,
                accessToken: accessToken
            )
            recentHistory = response.history
            historyTotal = response.total
            historyHasMore = response.hasMore
        } catch {
            recentHistory = []
            historyTotal = 0
            historyHasMore = false
        }
    }

    private func transition(to state: GarmentLifecycleState, note: String?) async {
        guard state != garment.currentState else { return }
        guard let accessToken = sessionStore.bearerToken() else { return }

        isTransitioningState = true
        errorMessage = nil
        successMessage = nil
        defer {
            isTransitioningState = false
            pendingState = nil
        }

        do {
            let response = try await apiClient.transitionGarmentState(
                garmentId: garment.id,
                newState: state,
                note: note,
                accessToken: accessToken
            )
            garment = response.garment
            recentHistory = response.recentHistory
            historyTotal = response.total
            historyHasMore = response.hasMore
            successMessage = "State updated."
            onChanged()
        } catch {
            errorMessage = "Could not update state. Check the connection and try again."
        }
    }

    private func upload(_ item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self) {
                await upload(data: data, fileName: "library-photo.jpg", mimeType: "image/jpeg")
            }
        } catch {
            failedPhotos.append(FailedGarmentPhoto(data: Data(), fileName: "library-photo.jpg", mimeType: "image/jpeg"))
        }
        selectedPhotoItem = nil
    }

    private func upload(_ failed: FailedGarmentPhoto) async {
        failedPhotos.removeAll { $0.id == failed.id }
        await upload(data: failed.data, fileName: failed.fileName, mimeType: failed.mimeType)
    }

    private func upload(data: Data, fileName: String, mimeType: String) async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        isUploadingPhoto = true
        defer { isUploadingPhoto = false }

        do {
            let image = try await apiClient.uploadGarmentImage(
                garmentId: garment.id,
                data: data,
                fileName: fileName,
                mimeType: mimeType,
                accessToken: accessToken
            )
            images.append(image)
            images.sort { $0.sortOrder < $1.sortOrder }
        } catch {
            failedPhotos.append(FailedGarmentPhoto(data: data, fileName: fileName, mimeType: mimeType))
        }
    }

    private func archiveImage(_ image: GarmentImage) async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            _ = try await apiClient.archiveGarmentImage(id: image.id, accessToken: accessToken)
            images.removeAll { $0.id == image.id }
        } catch {
            errorMessage = "Could not remove photo. Check the connection and try again."
        }
    }

    private func archive() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            _ = try await apiClient.archiveGarment(id: garment.id, accessToken: accessToken)
            onChanged()
            dismiss()
        } catch {
            errorMessage = "Could not archive. Check the connection and try again."
        }
    }
}

private struct StateTransitionNoteSheet: View {
    let targetState: GarmentLifecycleState
    @Binding var note: String
    let onUpdate: (String) -> Void
    let onSkip: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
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

private struct StateHistoryRowView: View {
    let history: GarmentStateHistory

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: history.newState.systemImageName)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                    Text(history.actorDisplayName)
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

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
            Spacer(minLength: 16)
            Text(value)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(.secondary)
        }
    }
}

private extension GarmentLifecycleState {
    var systemImageName: String {
        switch self {
        case .inCloset: "archivebox"
        case .toWash: "washer"
        case .lentOut: "arrowshape.turn.up.right"
        case .declutterCandidate: "tray.and.arrow.up"
        }
    }
}

private func label(for id: String, in entries: [DictionaryFallbackEntry]) -> String {
    entries.first { $0.id == id }?.label ?? id
}
