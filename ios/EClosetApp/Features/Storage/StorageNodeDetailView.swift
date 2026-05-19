import SwiftUI

struct StorageNodeDetailView: View {
    let node: StorageNode
    let childLocations: [StorageNode]
    let directGarments: [Garment]
    let onAddGarment: () -> Void
    let onAddChild: () -> Void
    let onRename: () -> Void
    let onMove: () -> Void
    let onDelete: () -> Void

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(node.name)
                        .font(.title3.weight(.semibold))
                    Text(node.fullPath)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
                CountRow(label: "Direct garments", value: node.directGarmentCount)
                CountRow(label: "Subtree garments", value: node.subtreeGarmentCount)
            }

            Section("Actions") {
                Button("Add Garment", systemImage: "plus") { onAddGarment() }
                Button("Add Child Location", systemImage: "plus") { onAddChild() }
                Button("Rename Location", systemImage: "pencil") { onRename() }
                Button("Move Location", systemImage: "arrow.up.and.down.and.arrow.left.and.right") { onMove() }
                Button("Delete Location", systemImage: "trash", role: .destructive) { onDelete() }
            }

            Section("Child Locations") {
                if childLocations.isEmpty {
                    Text("No child locations")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(childLocations) { child in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(child.name)
                            Text(child.fullPath)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Direct Garments") {
                if directGarments.isEmpty {
                    Text("No direct garments")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(directGarments) { garment in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(garment.name)
                            Text("\(garment.fitStatus.label) · \(garment.currentState.label)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

private struct CountRow: View {
    let label: String
    let value: Int

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text("\(value)")
                .foregroundStyle(.secondary)
        }
    }
}
