import Foundation

enum GarmentFitStatus: String, Codable, CaseIterable, Equatable, Identifiable {
    case tooLarge = "TooLarge"
    case fits = "Fits"
    case tooSmall = "TooSmall"
    case unknown = "Unknown"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .tooLarge: "Too large"
        case .fits: "Fits"
        case .tooSmall: "Too small"
        case .unknown: "Unknown"
        }
    }

    static func fromDictionaryId(_ id: String) -> GarmentFitStatus {
        switch id {
        case "too_large": .tooLarge
        case "fits": .fits
        case "too_small": .tooSmall
        default: .unknown
        }
    }
}

enum GarmentLifecycleState: String, Codable, CaseIterable, Equatable, Identifiable {
    case inCloset = "InCloset"
    case toWash = "ToWash"
    case lentOut = "LentOut"
    case declutterCandidate = "DeclutterCandidate"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .inCloset: "In closet"
        case .toWash: "To wash"
        case .lentOut: "Lent out"
        case .declutterCandidate: "Declutter candidate"
        }
    }

    static func fromDictionaryId(_ id: String) -> GarmentLifecycleState {
        switch id {
        case "to_wash": .toWash
        case "lent_out": .lentOut
        case "declutter_candidate": .declutterCandidate
        default: .inCloset
        }
    }
}

struct Garment: Codable, Equatable, Identifiable {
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

    enum CodingKeys: String, CodingKey {
        case id
        case householdId
        case familyMemberId
        case storageNodeId
        case name
        case categoryKey
        case seasonKeys
        case sizeNote
        case fitStatus
        case currentState
        case ownerDisplayName
        case storageFullPath
        case images
        case createdAt
        case updatedAt
        case version
    }

    init(
        id: String,
        householdId: String,
        familyMemberId: String,
        storageNodeId: String,
        name: String,
        categoryKey: String,
        seasonKeys: [String],
        sizeNote: String?,
        fitStatus: GarmentFitStatus,
        currentState: GarmentLifecycleState,
        ownerDisplayName: String,
        storageFullPath: String,
        images: [GarmentImage]? = nil,
        createdAt: Date,
        updatedAt: Date,
        version: Int
    ) {
        self.id = id
        self.householdId = householdId
        self.familyMemberId = familyMemberId
        self.storageNodeId = storageNodeId
        self.name = name
        self.categoryKey = categoryKey
        self.seasonKeys = seasonKeys
        self.sizeNote = sizeNote
        self.fitStatus = fitStatus
        self.currentState = currentState
        self.ownerDisplayName = ownerDisplayName
        self.storageFullPath = storageFullPath
        self.images = images
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.version = version
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        householdId = try container.decode(String.self, forKey: .householdId)
        familyMemberId = try container.decode(String.self, forKey: .familyMemberId)
        storageNodeId = try container.decode(String.self, forKey: .storageNodeId)
        name = try container.decode(String.self, forKey: .name)
        categoryKey = try container.decode(String.self, forKey: .categoryKey)
        seasonKeys = try container.decode([String].self, forKey: .seasonKeys)
        sizeNote = try container.decodeIfPresent(String.self, forKey: .sizeNote)
        fitStatus = try container.decode(GarmentFitStatus.self, forKey: .fitStatus)
        currentState = try container.decode(GarmentLifecycleState.self, forKey: .currentState)
        ownerDisplayName = try container.decode(String.self, forKey: .ownerDisplayName)
        storageFullPath = try container.decode(String.self, forKey: .storageFullPath)
        images = try container.decodeIfPresent([GarmentImage].self, forKey: .images)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        version = try container.decode(Int.self, forKey: .version)
    }
}

struct GarmentRecentListResponse: Decodable, Equatable {
    let garments: [Garment]
}

struct GarmentStateHistory: Codable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let garmentId: String
    let previousState: GarmentLifecycleState?
    let newState: GarmentLifecycleState
    let actorUserId: String?
    let actorDisplayName: String
    let note: String?
    let changedAt: Date
}

struct GarmentStateTransitionRequest: Encodable, Equatable {
    let newState: GarmentLifecycleState
    let note: String?

    init(newState: GarmentLifecycleState, note: String?) {
        self.newState = newState
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.note = trimmedNote?.isEmpty == false ? trimmedNote : nil
    }
}

struct GarmentStateTransitionResponse: Decodable, Equatable {
    let garment: Garment
    let recentHistory: [GarmentStateHistory]
    let total: Int
    let hasMore: Bool
}

struct GarmentStateHistoryResponse: Decodable, Equatable {
    let garmentId: String
    let history: [GarmentStateHistory]
    let total: Int
    let hasMore: Bool
}

struct SaveGarmentRequest: Encodable {
    let name: String
    let familyMemberId: String
    let categoryKey: String
    let seasonKeys: [String]
    let storageNodeId: String
    let currentState: GarmentLifecycleState
    let sizeNote: String?
    let fitStatus: GarmentFitStatus
}
