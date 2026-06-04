import Foundation

struct DictionaryFallbackEntry: Equatable, Identifiable {
    let id: String
    let label: String
    let sortOrder: Int
}

enum DefaultDictionaries {
    static let categories: [DictionaryFallbackEntry] = [
        .init(id: "tops", label: "上衣", sortOrder: 10),
        .init(id: "bottoms", label: "下装", sortOrder: 20),
        .init(id: "outerwear", label: "外套", sortOrder: 30)
    ]

    static let seasons: [DictionaryFallbackEntry] = [
        .init(id: "spring", label: "春季", sortOrder: 10),
        .init(id: "summer", label: "夏季", sortOrder: 20),
        .init(id: "autumn", label: "秋季", sortOrder: 30),
        .init(id: "winter", label: "冬季", sortOrder: 40)
    ]

    static let fitStatuses: [DictionaryFallbackEntry] = [
        .init(id: "too_large", label: "偏大", sortOrder: 10),
        .init(id: "fits", label: "合身", sortOrder: 20),
        .init(id: "too_small", label: "偏小", sortOrder: 30),
        .init(id: "unknown", label: "未知", sortOrder: 40)
    ]

    static let garmentStates: [DictionaryFallbackEntry] = [
        .init(id: "in_closet", label: "在衣橱", sortOrder: 10),
        .init(id: "to_wash", label: "待清洗", sortOrder: 20),
        .init(id: "lent_out", label: "借出中", sortOrder: 30),
        .init(id: "declutter_candidate", label: "待断舍离", sortOrder: 40)
    ]
}
