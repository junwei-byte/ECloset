import SwiftUI
import SwiftData

@main
struct EClosetApp: App {
    private let apiClient = APIClient()
    private let localDraftStore = LocalDraftStore()

    var body: some Scene {
        WindowGroup {
            RootShellView(apiClient: apiClient)
                .modelContainer(localDraftStore.modelContainer)
        }
    }
}
