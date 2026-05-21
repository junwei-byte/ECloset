import Foundation

enum ReviewPendingReasonKey: String, Codable, CaseIterable, Equatable, Identifiable {
    case declutterCandidate = "declutter_candidate"
    case tooSmall = "too_small"
    case toWash = "to_wash"
    case lentOut = "lent_out"
    case tooLarge = "too_large"
    case unknownFit = "unknown_fit"

    var id: String { rawValue }
}

struct ReviewPendingReason: Codable, Equatable, Identifiable {
    let key: ReviewPendingReasonKey
    let label: String
    let severity: Int

    var id: String { key.rawValue }
}

struct ReviewPendingReasonSummary: Codable, Equatable, Identifiable {
    let key: ReviewPendingReasonKey
    let label: String
    let severity: Int
    let count: Int

    var id: String { key.rawValue }

    var reason: ReviewPendingReason {
        ReviewPendingReason(key: key, label: label, severity: severity)
    }
}

struct ReviewMemberSummary: Codable, Equatable, Identifiable {
    let id: String
    let displayName: String
    let totalGarmentCount: Int
    let pendingGarmentCount: Int
    let topPendingReasons: [ReviewPendingReasonSummary]
}

struct ReviewMemberSummaryResponse: Decodable, Equatable {
    let members: [ReviewMemberSummary]
}

enum ReviewMode: String, Codable, CaseIterable, Equatable, Identifiable {
    case pending
    case all

    var id: String { rawValue }

    var label: String {
        switch self {
        case .pending: "待处理"
        case .all: "全部"
        }
    }
}

struct ReviewGarmentQuery: Equatable {
    var mode: ReviewMode = .pending
    var seasonKeys: Set<String> = []
    var fitStatus: GarmentFitStatus?
    var categoryKey: String?
    var storageNodeId: String?
    var limit: Int = 50
    var offset: Int = 0

    var hasActiveFilters: Bool {
        mode != .pending ||
        !seasonKeys.isEmpty ||
        fitStatus != nil ||
        categoryKey != nil ||
        storageNodeId != nil
    }

    mutating func reset() {
        mode = .pending
        seasonKeys.removeAll()
        fitStatus = nil
        categoryKey = nil
        storageNodeId = nil
        limit = 50
        offset = 0
    }
}

struct ReviewGarment: Codable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let familyMemberId: String
    let storageNodeId: String
    let name: String
    let categoryKey: String
    let seasonKeys: [String]
    let sizeNote: String?
    let fitStatus: GarmentFitStatus
    let currentState: GarmentLifecycleState
    let ownerDisplayName: String
    let storageFullPath: String
    let images: [GarmentImage]?
    let createdAt: Date
    let updatedAt: Date
    let version: Int
    let pendingReasons: [ReviewPendingReason]

    var garment: Garment {
        Garment(
            id: id,
            householdId: householdId,
            familyMemberId: familyMemberId,
            storageNodeId: storageNodeId,
            name: name,
            categoryKey: categoryKey,
            seasonKeys: seasonKeys,
            sizeNote: sizeNote,
            fitStatus: fitStatus,
            currentState: currentState,
            ownerDisplayName: ownerDisplayName,
            storageFullPath: storageFullPath,
            images: images,
            createdAt: createdAt,
            updatedAt: updatedAt,
            version: version
        )
    }
}

struct ReviewGarmentListResponse: Decodable, Equatable {
    let items: [ReviewGarment]
    let total: Int
    let limit: Int
    let offset: Int
    let hasMore: Bool
}

