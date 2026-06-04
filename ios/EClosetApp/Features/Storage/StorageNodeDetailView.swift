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
    let onOpenGarment: ((Garment) -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    init(
        node: StorageNode,
        childLocations: [StorageNode],
        directGarments: [Garment],
        onAddGarment: @escaping () -> Void,
        onAddChild: @escaping () -> Void,
        onRename: @escaping () -> Void,
        onMove: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onOpenGarment: ((Garment) -> Void)? = nil
    ) {
        self.node = node
        self.childLocations = childLocations
        self.directGarments = directGarments
        self.onAddGarment = onAddGarment
        self.onAddChild = onAddChild
        self.onRename = onRename
        self.onMove = onMove
        self.onDelete = onDelete
        self.onOpenGarment = onOpenGarment
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
                headerCard
                actionCard
                childLocationsCard
                directGarmentsCard
            }
            .padding(IClosetTheme.Spacing.md)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }

    private var headerCard: some View {
        StorageDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: node.name, subtitle: node.fullPath) {
                    IClosetStatusBadge(title: "第 \(node.pathDepth + 1) 层", style: .info)
                }

                HStack(spacing: IClosetTheme.Spacing.sm) {
                    IClosetMetricCard(title: "直属衣物", value: "\(node.directGarmentCount)", systemImage: "tshirt", detail: "此位置", status: .info)
                    IClosetMetricCard(title: "总衣物", value: "\(node.subtreeGarmentCount)", systemImage: "archivebox", detail: "含子位置", status: .success)
                }
            }
        }
    }

    private var actionCard: some View {
        StorageDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "操作", subtitle: "管理这个收纳位置")

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: IClosetTheme.Spacing.sm) {
                    IClosetButton("添加衣物", systemImage: "plus") { onAddGarment() }
                    IClosetButton("添加子位置", systemImage: "folder.badge.plus", variant: .secondary) { onAddChild() }
                    IClosetButton("重命名", systemImage: "pencil", variant: .secondary) { onRename() }
                    IClosetButton("移动位置", systemImage: "arrow.up.and.down.and.arrow.left.and.right", variant: .secondary) { onMove() }
                }

                IClosetButton("删除位置", systemImage: "trash", variant: .destructive) { onDelete() }
            }
        }
    }

    private var childLocationsCard: some View {
        StorageDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "子位置", subtitle: "\(childLocations.count) 个下级收纳点")
                if childLocations.isEmpty {
                    emptyLine("还没有子位置")
                } else {
                    ForEach(childLocations) { child in
                        HStack(spacing: IClosetTheme.Spacing.sm) {
                            Image(systemName: "archivebox")
                                .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                                .frame(width: IClosetTheme.IconSize.md)
                            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                                Text(child.name)
                                    .font(IClosetTheme.Typography.label)
                                    .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                                Text("\(child.fullPath) · \(child.subtreeGarmentCount) 件")
                                    .font(IClosetTheme.Typography.caption)
                                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                                    .lineLimit(2)
                            }
                            Spacer(minLength: IClosetTheme.Spacing.xs)
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
        }
    }

    private var directGarmentsCard: some View {
        StorageDetailSurface {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                IClosetSectionHeader(title: "直属衣物", subtitle: "\(directGarments.count) 件直接放在这里")
                if directGarments.isEmpty {
                    emptyLine("这里还没有直属衣物")
                } else {
                    ForEach(directGarments) { garment in
                        if let onOpenGarment {
                            Button {
                                onOpenGarment(garment)
                            } label: {
                                directGarmentRow(garment)
                            }
                            .buttonStyle(.plain)
                        } else {
                            directGarmentRow(garment)
                        }
                    }
                }
            }
        }
    }

    private func directGarmentRow(_ garment: Garment) -> some View {
        HStack(spacing: IClosetTheme.Spacing.sm) {
            Image(systemName: "tshirt")
                .frame(width: 44, height: 44)
                .foregroundStyle(IClosetTheme.ColorToken.accentPrimary)
                .background(IClosetTheme.ColorToken.surfaceMuted.opacity(colorScheme == .dark ? 0.22 : 0.9), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous))
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                Text(garment.name)
                    .font(IClosetTheme.Typography.label)
                    .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                Text("\(garment.fitStatus.label) · \(garment.currentState.label)")
                    .font(IClosetTheme.Typography.caption)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            }
            Spacer(minLength: IClosetTheme.Spacing.xs)
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text)
            .font(IClosetTheme.Typography.caption)
            .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            .frame(minHeight: 44, alignment: .leading)
    }
}

private struct StorageDetailSurface<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.md) {
            content
        }
        .padding(IClosetTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.divider)
        }
    }
}
