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
    let createdAt: Date
    let updatedAt: Date
    let version: Int
}

struct GarmentRecentListResponse: Decodable, Equatable {
    let garments: [Garment]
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
