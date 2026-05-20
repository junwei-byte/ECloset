import SwiftUI

struct GarmentSearchFilterView: View {
    @Binding var query: GarmentSearchQuery
    let familyMembers: [FamilyMember]
    let storageNodes: [StorageNode]
    let onClear: () -> Void

    var body: some View {
        Form {
            Section {
                Picker("Owner", selection: $query.ownerId) {
                    Text("Any owner").tag(String?.none)
                    ForEach(familyMembers) { member in
                        Text(member.displayName).tag(Optional(member.id))
                    }
                }

                Picker("Category", selection: $query.categoryKey) {
                    Text("Any category").tag(String?.none)
                    ForEach(DefaultDictionaries.categories) { category in
                        Text(category.label).tag(Optional(category.id))
                    }
                }

                Picker("Storage location", selection: $query.storageNodeId) {
                    Text("Any location").tag(String?.none)
                    ForEach(storageNodes) { node in
                        Text(node.fullPath).tag(Optional(node.id))
                    }
                }
            }

            Section("Seasons") {
                ForEach(DefaultDictionaries.seasons) { season in
                    Toggle(season.label, isOn: seasonBinding(season.id))
                }
            }

            Section {
                Picker("State", selection: $query.state) {
                    Text("Any state").tag(GarmentLifecycleState?.none)
                    ForEach(DefaultDictionaries.garmentStates) { entry in
                        let state = GarmentLifecycleState.fromDictionaryId(entry.id)
                        Text(entry.label).tag(Optional(state))
                    }
                }

                Picker("Fit", selection: $query.fitStatus) {
                    Text("Any fit").tag(GarmentFitStatus?.none)
                    ForEach(DefaultDictionaries.fitStatuses) { entry in
                        let status = GarmentFitStatus.fromDictionaryId(entry.id)
                        Text(entry.label).tag(Optional(status))
                    }
                }
            }

            Section {
                Button("Clear Filters", systemImage: "xmark.circle") {
                    onClear()
                }
                .disabled(!query.hasActiveFilters)
            }
        }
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
