import PhotosUI
import SwiftUI
import UIKit

struct GarmentFormView: View {
    enum Mode {
        case create
        case edit(Garment)

        var title: String {
            switch self {
            case .create: "添加衣物"
            case .edit: "编辑衣物"
            }
        }
    }

    let mode: Mode
    let preselectedStorageNodeId: String?
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onSaved: (Garment, [GarmentPhotoDraft]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var familyMembers: [FamilyMember] = []
    @State private var storageNodes: [StorageNode] = []
    @State private var draftPhotos: [GarmentPhotoDraft] = []
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var name: String
    @State private var familyMemberId: String?
    @State private var categoryKey: String?
    @State private var seasonKeys: Set<String>
    @State private var storageNodeId: String?
    @State private var currentState: GarmentLifecycleState
    @State private var fitStatus: GarmentFitStatus
    @State private var sizeNote: String
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var isShowingPhotoOptions = false
    @State private var isShowingPhotoLibrary = false
    @State private var isShowingCamera = false
    @State private var isShowingStateNote = false
    @State private var pendingTransitionState: GarmentLifecycleState?
    @State private var pendingSavedGarment: Garment?
    @State private var transitionNote = ""

    init(
        mode: Mode,
        preselectedStorageNodeId: String?,
        apiClient: APIClient,
        sessionStore: SessionStore,
        onSaved: @escaping (Garment) -> Void
    ) {
        self.init(
            mode: mode,
            preselectedStorageNodeId: preselectedStorageNodeId,
            apiClient: apiClient,
            sessionStore: sessionStore,
            onSavedWithPhotos: { garment, _ in onSaved(garment) }
        )
    }

    init(
        mode: Mode,
        preselectedStorageNodeId: String?,
        apiClient: APIClient,
        sessionStore: SessionStore,
        onSavedWithPhotos: @escaping (Garment, [GarmentPhotoDraft]) -> Void
    ) {
        self.mode = mode
        self.preselectedStorageNodeId = preselectedStorageNodeId
        self.apiClient = apiClient
        self.sessionStore = sessionStore
        self.onSaved = onSavedWithPhotos

        switch mode {
        case .create:
            _name = State(initialValue: "")
            _familyMemberId = State(initialValue: nil)
            _categoryKey = State(initialValue: DefaultDictionaries.categories.first?.id)
            _seasonKeys = State(initialValue: [])
            _storageNodeId = State(initialValue: preselectedStorageNodeId)
            _currentState = State(initialValue: .inCloset)
            _fitStatus = State(initialValue: .unknown)
            _sizeNote = State(initialValue: "")
        case .edit(let garment):
            _name = State(initialValue: garment.name)
            _familyMemberId = State(initialValue: garment.familyMemberId)
            _categoryKey = State(initialValue: garment.categoryKey)
            _seasonKeys = State(initialValue: Set(garment.seasonKeys))
            _storageNodeId = State(initialValue: garment.storageNodeId)
            _currentState = State(initialValue: garment.currentState)
            _fitStatus = State(initialValue: garment.fitStatus)
            _sizeNote = State(initialValue: garment.sizeNote ?? "")
        }
    }

    var body: some View {
        Form {
            Section {
                TextField("衣物名称", text: $name)
                    .textInputAutocapitalization(.words)

                Picker("所属成员", selection: $familyMemberId) {
                    Text("选择成员").tag(String?.none)
                    ForEach(familyMembers) { member in
                        Text(member.displayName).tag(Optional(member.id))
                    }
                }

                Picker("分类", selection: $categoryKey) {
                    Text("选择分类").tag(String?.none)
                    ForEach(DefaultDictionaries.categories) { category in
                        Text(category.label).tag(Optional(category.id))
                    }
                }

                Picker("收纳位置", selection: $storageNodeId) {
                    Text("选择位置").tag(String?.none)
                    ForEach(storageNodes) { node in
                        Text(node.fullPath).tag(Optional(node.id))
                    }
                }
            }

            Section("季节") {
                ForEach(DefaultDictionaries.seasons) { season in
                    Toggle(season.label, isOn: seasonBinding(season.id))
                }
            }

            Section {
                Picker("状态", selection: $currentState) {
                    ForEach(DefaultDictionaries.garmentStates) { entry in
                        let state = GarmentLifecycleState.fromDictionaryId(entry.id)
                        Text(entry.label).tag(state)
                    }
                }

                Picker("适穿", selection: $fitStatus) {
                    ForEach(DefaultDictionaries.fitStatuses) { entry in
                        let status = GarmentFitStatus.fromDictionaryId(entry.id)
                        Text(entry.label).tag(status)
                    }
                }

                TextField("尺码备注", text: $sizeNote, axis: .vertical)
                    .lineLimit(2...4)
            }

            if case .create = mode {
                Section("照片") {
                    photoDraftStrip

                    Button("添加照片", systemImage: "camera") {
                        isShowingPhotoOptions = true
                    }
                    .disabled(draftPhotos.count >= 5)

                    if draftPhotos.count >= 5 {
                        Text("每件衣物最多保留 5 张有效照片。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle(mode.title)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    Task { await save() }
                }
                .disabled(!canSave || isSaving)
            }
        }
        .task {
            await loadPickers()
        }
        .garmentPhotoPicker(isPresented: $isShowingPhotoLibrary, selectedItem: $selectedPhotoItem)
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task { await appendDraftPhoto(from: item) }
        }
        .sheet(isPresented: $isShowingCamera) {
            CameraCaptureView { data in
                isShowingCamera = false
                appendDraftPhoto(data: data, fileName: "camera-photo.jpg", mimeType: "image/jpeg")
            } onCancel: {
                isShowingCamera = false
            }
        }
        .confirmationDialog("添加照片", isPresented: $isShowingPhotoOptions, titleVisibility: .visible) {
            Button("拍照") {
                isShowingCamera = true
            }
            Button("从相册选择") {
                isShowingPhotoLibrary = true
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $isShowingStateNote) {
            StateTransitionNoteSheet(
                targetState: pendingTransitionState ?? currentState,
                note: $transitionNote,
                onUpdate: { note in
                    guard let state = pendingTransitionState else { return }
                    Task { await transitionEditedGarment(to: state, note: note) }
                },
                onSkip: {
                    guard let state = pendingTransitionState else { return }
                    Task { await transitionEditedGarment(to: state, note: nil) }
                }
            )
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        familyMemberId != nil &&
        categoryKey != nil &&
        !seasonKeys.isEmpty &&
        storageNodeId != nil
    }

    private var photoDraftStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: IClosetTheme.Spacing.sm) {
                if draftPhotos.isEmpty {
                    RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                        .fill(IClosetTheme.ColorToken.surfaceMuted)
                        .frame(width: 112, height: 126)
                        .overlay {
                            VStack(spacing: IClosetTheme.Spacing.xs) {
                                Image(systemName: "photo")
                                Text("暂无照片")
                                    .font(IClosetTheme.Typography.caption)
                            }
                            .foregroundStyle(.secondary)
                        }
                        .accessibilityLabel("暂无待上传衣物照片")
                }

                ForEach(draftPhotos) { draft in
                    GarmentPhotoDraftTile(draft: draft) {
                        draftPhotos.removeAll { $0.id == draft.id }
                    }
                }
            }
            .padding(.vertical, IClosetTheme.Spacing.xxs)
        }
    }

    private func seasonBinding(_ id: String) -> Binding<Bool> {
        Binding {
            seasonKeys.contains(id)
        } set: { isSelected in
            if isSelected {
                seasonKeys.insert(id)
            } else {
                seasonKeys.remove(id)
            }
        }
    }

    private func loadPickers() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            async let members = apiClient.listFamilyMembers(accessToken: accessToken)
            async let locations = apiClient.listStorageNodes(accessToken: accessToken)
            familyMembers = try await members
            storageNodes = try await locations
        } catch {
            errorMessage = "暂时无法加载表单选项，请检查连接后重试。"
        }
    }

    private func save() async {
        guard let accessToken = sessionStore.bearerToken(),
              let familyMemberId,
              let categoryKey,
              let storageNodeId else {
            return
        }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let request = SaveGarmentRequest(
            name: name,
            familyMemberId: familyMemberId,
            categoryKey: categoryKey,
            seasonKeys: Array(seasonKeys).sorted(),
            storageNodeId: storageNodeId,
            currentState: requestState,
            sizeNote: sizeNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : sizeNote,
            fitStatus: fitStatus
        )

        do {
            let garment: Garment
            switch mode {
            case .create:
                garment = try await apiClient.createGarment(request, accessToken: accessToken)
            case .edit(let existing):
                garment = try await apiClient.updateGarment(id: existing.id, request: request, accessToken: accessToken)
                if currentState != existing.currentState {
                    pendingSavedGarment = garment
                    pendingTransitionState = currentState
                    transitionNote = ""
                    isShowingStateNote = true
                    return
                }
            }
            let photosToUpload: [GarmentPhotoDraft]
            if case .create = mode {
                photosToUpload = draftPhotos
            } else {
                photosToUpload = []
            }
            onSaved(garment, photosToUpload)
            dismiss()
        } catch {
            errorMessage = "暂时无法保存，请检查连接后重试。"
        }
    }

    private var requestState: GarmentLifecycleState {
        switch mode {
        case .create:
            currentState
        case .edit(let existing):
            currentState == existing.currentState ? currentState : existing.currentState
        }
    }

    private func transitionEditedGarment(to state: GarmentLifecycleState, note: String?) async {
        guard let accessToken = sessionStore.bearerToken(),
              let pendingSavedGarment else {
            return
        }
        isSaving = true
        errorMessage = nil
        defer {
            isSaving = false
            pendingTransitionState = nil
        }

        do {
            let response = try await apiClient.transitionGarmentState(
                garmentId: pendingSavedGarment.id,
                newState: state,
                note: note,
                accessToken: accessToken
            )
            onSaved(response.garment, [])
            dismiss()
        } catch {
            currentState = pendingSavedGarment.currentState
            errorMessage = "暂时无法更新状态，请检查连接后重试。"
        }
    }

    private func appendDraftPhoto(from item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self) {
                appendDraftPhoto(data: data, fileName: "library-photo.jpg", mimeType: "image/jpeg")
            }
        } catch {
            errorMessage = "暂时无法添加照片，请稍后重试。"
        }
        selectedPhotoItem = nil
    }

    private func appendDraftPhoto(data: Data, fileName: String, mimeType: String) {
        guard draftPhotos.count < 5 else { return }
        draftPhotos.append(GarmentPhotoDraft(data: data, fileName: fileName, mimeType: mimeType))
    }
}

private struct GarmentPhotoDraftTile: View {
    let draft: GarmentPhotoDraft
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            Group {
                if let uiImage = UIImage(data: draft.data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                        .fill(IClosetTheme.ColorToken.warning.opacity(0.14))
                        .overlay {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundStyle(IClosetTheme.ColorToken.warning)
                        }
                }
            }
            .frame(width: 112, height: 126)
            .clipShape(RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))

            Button("移除", role: .destructive, action: onRemove)
                .font(IClosetTheme.Typography.caption)
                .frame(minHeight: 44, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("待上传衣物照片")
    }
}
