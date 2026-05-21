import SwiftUI

struct ReviewRootView: View {
    let apiClient: APIClient
    @ObservedObject var sessionStore: SessionStore

    var body: some View {
        ContentUnavailableView {
            Label("整理", systemImage: "checklist")
        } description: {
            Text("Review member summaries and pending garments will appear here.")
        }
        .navigationTitle("整理")
    }
}

#Preview {
    ReviewRootView(apiClient: .preview, sessionStore: SessionStore(apiClient: .preview))
}

