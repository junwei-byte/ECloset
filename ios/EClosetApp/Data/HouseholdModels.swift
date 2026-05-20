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
    let storageNodes: [StorageNode]
    let recentGarments: [Garment]
    let permissions: PermissionSummary?
    let serverTime: Date
    let serverVersion: Int?

    enum CodingKeys: String, CodingKey {
        case needsHouseholdOnboarding
        case currentUser
        case household
        case membership
        case familyMembers
        case storageNodes
        case recentGarments
        case permissions
        case serverTime
        case serverVersion
    }

    init(
        needsHouseholdOnboarding: Bool,
        currentUser: AuthUser?,
        household: Household?,
        membership: HouseholdMembership?,
        familyMembers: [FamilyMember]?,
        storageNodes: [StorageNode] = [],
        recentGarments: [Garment] = [],
        permissions: PermissionSummary?,
        serverTime: Date,
        serverVersion: Int?
    ) {
        self.needsHouseholdOnboarding = needsHouseholdOnboarding
        self.currentUser = currentUser
        self.household = household
        self.membership = membership
        self.familyMembers = familyMembers
        self.storageNodes = storageNodes
        self.recentGarments = recentGarments
        self.permissions = permissions
        self.serverTime = serverTime
        self.serverVersion = serverVersion
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        needsHouseholdOnboarding = try container.decode(Bool.self, forKey: .needsHouseholdOnboarding)
        currentUser = try container.decodeIfPresent(AuthUser.self, forKey: .currentUser)
        household = try container.decodeIfPresent(Household.self, forKey: .household)
        membership = try container.decodeIfPresent(HouseholdMembership.self, forKey: .membership)
        familyMembers = try container.decodeIfPresent([FamilyMember].self, forKey: .familyMembers)
        storageNodes = try container.decodeIfPresent([StorageNode].self, forKey: .storageNodes) ?? []
        recentGarments = try container.decodeIfPresent([Garment].self, forKey: .recentGarments) ?? []
        permissions = try container.decodeIfPresent(PermissionSummary.self, forKey: .permissions)
        serverTime = try container.decode(Date.self, forKey: .serverTime)
        serverVersion = try container.decodeIfPresent(Int.self, forKey: .serverVersion)
    }
}

struct CreateHouseholdRequest: Encodable {
    let name: String
}

struct JoinHouseholdRequest: Encodable {
    let code: String
}
