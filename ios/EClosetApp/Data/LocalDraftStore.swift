import Foundation
import SwiftData

@Model
final class LocalGarmentDraft {
    @Attribute(.unique) var id: String
    var title: String
    var updatedAt: Date

    init(id: String, title: String, updatedAt: Date = .now) {
        self.id = id
        self.title = title
        self.updatedAt = updatedAt
    }
}

struct LocalDraftStore {
    let modelContainer: ModelContainer

    init() {
        let schema = Schema([LocalGarmentDraft.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        self.modelContainer = try! ModelContainer(for: schema, configurations: [configuration])
    }
}
