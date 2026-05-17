import Foundation

struct DictionaryFallbackEntry: Equatable, Identifiable {
    let id: String
    let label: String
    let sortOrder: Int
}

enum DefaultDictionaries {
    static let categories: [DictionaryFallbackEntry] = [
        .init(id: "tops", label: "Tops", sortOrder: 10),
        .init(id: "bottoms", label: "Bottoms", sortOrder: 20),
        .init(id: "outerwear", label: "Outerwear", sortOrder: 30)
    ]

    static let seasons: [DictionaryFallbackEntry] = [
        .init(id: "spring", label: "Spring", sortOrder: 10),
        .init(id: "summer", label: "Summer", sortOrder: 20),
        .init(id: "autumn", label: "Autumn", sortOrder: 30),
        .init(id: "winter", label: "Winter", sortOrder: 40)
    ]

    static let fitStatuses: [DictionaryFallbackEntry] = [
        .init(id: "too_large", label: "Too large", sortOrder: 10),
        .init(id: "fits", label: "Fits", sortOrder: 20),
        .init(id: "too_small", label: "Too small", sortOrder: 30),
        .init(id: "unknown", label: "Unknown", sortOrder: 40)
    ]

    static let garmentStates: [DictionaryFallbackEntry] = [
        .init(id: "in_closet", label: "In closet", sortOrder: 10),
        .init(id: "to_wash", label: "To wash", sortOrder: 20),
        .init(id: "lent_out", label: "Lent out", sortOrder: 30),
        .init(id: "declutter_candidate", label: "Declutter candidate", sortOrder: 40)
    ]
}
