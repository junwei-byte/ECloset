import PhotosUI
import SwiftUI

struct GarmentDetailView: View {
    let garment: Garment
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore
    let onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var images: [GarmentImage] = []
    @State private var failedPhotos: [FailedGarmentPhoto] = []
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isShowingEdit = false
    @State private var isShowingPhotoOptions = false
    @State private var isShowingPhotoLibrary = false
    @State private var isShowingCamera = false
    @State private var isShowingArchiveConfirmation = false
    @State private var isUploadingPhoto = false
    @State private var errorMessage: String?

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
                ) { _ in
                    onChanged()
                    dismiss()
                }
            }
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

    private func loadImages() async {
        guard let accessToken = sessionStore.bearerToken() else { return }
        do {
            images = try await apiClient.listGarmentImages(garmentId: garment.id, accessToken: accessToken).images
        } catch {
            images = []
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

private func label(for id: String, in entries: [DictionaryFallbackEntry]) -> String {
    entries.first { $0.id == id }?.label ?? id
}
