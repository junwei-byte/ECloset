import SwiftUI

struct StorageTreeView: View {
    let nodes: [StorageNode]
    @Binding var selectedNodeID: String?
    var excludedNodeIDs: Set<String> = []
    var onSelect: (StorageNode) -> Void

    var body: some View {
        List {
            ForEach(flattenedNodes, id: \.node.id) { item in
                if !excludedNodeIDs.contains(item.node.id) {
                    Button {
                        selectedNodeID = item.node.id
                        onSelect(item.node)
                    } label: {
                        StorageNodeRow(node: item.node, depth: item.depth, isSelected: selectedNodeID == item.node.id)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.sidebar)
    }

    private var flattenedNodes: [StorageTreeItem] {
        flatten(parentId: nil, depth: 0)
    }

    private func flatten(parentId: String?, depth: Int) -> [StorageTreeItem] {
        children(of: parentId).flatMap { node in
            [StorageTreeItem(node: node, depth: depth)] + flatten(parentId: node.id, depth: depth + 1)
        }
    }

    private func children(of parentId: String?) -> [StorageNode] {
        nodes
            .filter { $0.parentId == parentId }
            .sorted { lhs, rhs in
                if lhs.sortOrder == rhs.sortOrder {
                    return lhs.createdAt < rhs.createdAt
                }
                return lhs.sortOrder < rhs.sortOrder
            }
    }
}

private struct StorageTreeItem {
    let node: StorageNode
    let depth: Int
}

private struct StorageNodeRow: View {
    let node: StorageNode
    let depth: Int
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "archivebox")
                .foregroundStyle(isSelected ? .blue : .secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(node.name)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text("\(node.directGarmentCount) direct, \(node.subtreeGarmentCount) total")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
        }
        .padding(.leading, CGFloat(depth) * 16)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .background(isSelected ? Color.blue.opacity(0.12) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
