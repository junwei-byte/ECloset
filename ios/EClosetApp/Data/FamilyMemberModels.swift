import Foundation

struct FamilyMember: Decodable, Equatable, Identifiable {
    let id: String
    let householdId: String
    let displayName: String
    let birthYear: Int?
    let birthMonth: Int?
    let birthMonthKnown: Bool
    let avatarColor: String?
    let tagKeys: [String]
    let archivedAt: Date?
}

struct SaveFamilyMemberRequest: Encodable {
    let displayName: String
    let birthMonthKnown: Bool
    let birthYear: Int?
    let birthMonth: Int?
    let avatarColor: String?
    let tagKeys: [String]?
}
