import SwiftUI

struct StorageTreeView: View {
    let nodes: [StorageNode]
    @Binding var selectedNodeID: String?
    var excludedNodeIDs: Set<String> = []
    var onSelect: (StorageNode) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: IClosetTheme.Spacing.xs) {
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
            .padding(IClosetTheme.Spacing.sm)
        }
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
    @Environment(\.colorScheme) private var colorScheme

    let node: StorageNode
    let depth: Int
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .top, spacing: IClosetTheme.Spacing.sm) {
            depthRail

            Image(systemName: node.parentId == nil ? "archivebox.fill" : "archivebox")
                .font(.system(size: IClosetTheme.IconSize.sm, weight: .semibold))
                .foregroundStyle(isSelected ? IClosetTheme.ColorToken.accentPrimary : IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                .frame(width: IClosetTheme.IconSize.md, height: 28)

            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                Text(node.name)
                    .font(IClosetTheme.Typography.label)
                    .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                    .lineLimit(1)

                Text(node.fullPath)
                    .font(.caption2)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                    .lineLimit(1)

                HStack(spacing: IClosetTheme.Spacing.xs) {
                    countBadge("\(node.directGarmentCount) 直属")
                    countBadge("\(node.subtreeGarmentCount) 总计")
                }
            }

            Spacer(minLength: IClosetTheme.Spacing.xs)
        }
        .frame(minHeight: 56)
        .padding(.leading, CGFloat(depth) * IClosetTheme.Spacing.md)
        .padding(.vertical, IClosetTheme.Spacing.xs)
        .padding(.horizontal, IClosetTheme.Spacing.sm)
        .contentShape(RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .background(rowBackground)
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(isSelected ? IClosetTheme.ColorToken.accentPrimary.opacity(0.34) : IClosetTheme.ColorToken.divider.opacity(0.72))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(node.name)，\(node.fullPath)，直属 \(node.directGarmentCount) 件，总计 \(node.subtreeGarmentCount) 件")
    }

    private var depthRail: some View {
        RoundedRectangle(cornerRadius: IClosetTheme.Radius.pill, style: .continuous)
            .fill(isSelected ? IClosetTheme.ColorToken.accentPrimary : IClosetTheme.ColorToken.divider)
            .frame(width: 3, height: 44)
            .opacity(depth == 0 ? 0.5 : 1)
            .accessibilityHidden(true)
    }

    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
            .fill(isSelected ? IClosetTheme.ColorToken.accentPrimary.opacity(colorScheme == .dark ? 0.26 : 0.1) : IClosetTheme.ColorToken.surface(for: colorScheme))
    }

    private func countBadge(_ title: String) -> some View {
        Text(title)
            .font(.caption2.weight(.medium))
            .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            .padding(.horizontal, IClosetTheme.Spacing.xs)
            .padding(.vertical, IClosetTheme.Spacing.xxs)
            .background(IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.2 : 0.86), in: Capsule(style: .continuous))
    }
}
