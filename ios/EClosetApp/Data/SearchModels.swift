import Foundation

struct GarmentSearchQuery: Equatable {
    var keyword: String = ""
    var ownerId: String?
    var categoryKey: String?
    var seasonKeys: Set<String> = []
    var state: GarmentLifecycleState?
    var fitStatus: GarmentFitStatus?
    var storageNodeId: String?
    var limit: Int = 50

    var hasActiveFilters: Bool {
        !keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        ownerId != nil ||
        categoryKey != nil ||
        !seasonKeys.isEmpty ||
        state != nil ||
        fitStatus != nil ||
        storageNodeId != nil
    }

    mutating func clear() {
        keyword = ""
        ownerId = nil
        categoryKey = nil
        seasonKeys.removeAll()
        state = nil
        fitStatus = nil
        storageNodeId = nil
    }
}

struct GarmentSearchResponse: Decodable, Equatable {
    let garments: [Garment]
    let total: Int
}
