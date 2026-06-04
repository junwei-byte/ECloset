import SwiftUI

struct GarmentSearchFilterView: View {
    @Binding var query: GarmentSearchQuery
    let familyMembers: [FamilyMember]
    let storageNodes: [StorageNode]
    let onClear: () -> Void

    var body: some View {
        Form {
            Section("基础") {
                Picker("归属人", selection: $query.ownerId) {
                    Text("全部成员").tag(String?.none)
                    ForEach(familyMembers) { member in
                        Text(member.displayName).tag(Optional(member.id))
                    }
                }

                Picker("分类", selection: $query.categoryKey) {
                    Text("全部分类").tag(String?.none)
                    ForEach(DefaultDictionaries.categories) { category in
                        Text(category.label).tag(Optional(category.id))
                    }
                }

                Picker("收纳位置", selection: $query.storageNodeId) {
                    Text("全部位置").tag(String?.none)
                    ForEach(storageNodes) { node in
                        Text(node.fullPath).tag(Optional(node.id))
                    }
                }
            }

            Section("季节") {
                ForEach(DefaultDictionaries.seasons) { season in
                    Toggle(season.label, isOn: seasonBinding(season.id))
                }
            }

            Section("状态") {
                Picker("衣物状态", selection: $query.state) {
                    Text("全部状态").tag(GarmentLifecycleState?.none)
                    ForEach(DefaultDictionaries.garmentStates) { entry in
                        let state = GarmentLifecycleState.fromDictionaryId(entry.id)
                        Text(entry.label).tag(Optional(state))
                    }
                }

                Picker("适穿", selection: $query.fitStatus) {
                    Text("全部适穿").tag(GarmentFitStatus?.none)
                    ForEach(DefaultDictionaries.fitStatuses) { entry in
                        let status = GarmentFitStatus.fromDictionaryId(entry.id)
                        Text(entry.label).tag(Optional(status))
                    }
                }
            }

            Section {
                Button("清除筛选", systemImage: "xmark.circle") {
                    onClear()
                }
                .disabled(!query.hasActiveFilters)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func seasonBinding(_ id: String) -> Binding<Bool> {
        Binding {
            query.seasonKeys.contains(id)
        } set: { isSelected in
            if isSelected {
                query.seasonKeys.insert(id)
            } else {
                query.seasonKeys.remove(id)
            }
        }
    }
}
