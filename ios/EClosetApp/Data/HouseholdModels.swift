import Foundation

struct Household: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let version: Int
    let serverVersion: Int
}

struct HouseholdMembership: Codable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let userId: String
    let role: HouseholdRole
}

enum HouseholdRole: String, Codable, Equatable {
    case admin = "Admin"
    case member = "Member"
}

struct PermissionSummary: Codable, Equatable {
    let canManageHousehold: Bool
    let canManageInvites: Bool
    let canManageMembers: Bool
    let canManageStorage: Bool
    let canManageGarments: Bool
    let canManageGarmentState: Bool
}

struct HouseholdBootstrap: Codable, Equatable {
    let needsHouseholdOnboarding: Bool
    let currentUser: AuthUser?
    let household: Household?
    let membership: HouseholdMembership?
    let familyMembers: [FamilyMember]?
    let permissions: PermissionSummary?
    let serverTime: Date
    let serverVersion: Int?
}

struct CreateHouseholdRequest: Encodable {
    let name: String
}

struct JoinHouseholdRequest: Encodable {
    let code: String
}
