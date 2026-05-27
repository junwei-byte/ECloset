import SwiftUI

struct IClosetDesignSystemPreview: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.lg) {
                IClosetSectionHeader(title: "iCloset", subtitle: "Design tokens and component catalog")

                tokenSwatches

                VStack(alignment: .leading, spacing: IClosetTheme.Spacing.sm) {
                    IClosetSectionHeader(title: "Buttons")
                    IClosetButton("主要操作", systemImage: "plus") {}
                    IClosetButton("次要操作", systemImage: "tray.full", variant: .secondary) {}
                    IClosetButton("安静操作", systemImage: "ellipsis", variant: .quiet) {}
                    IClosetButton("移除", systemImage: "trash", variant: .destructive) {}
                }

                IClosetGlassToolbar {
                    IClosetChip("筛选", systemImage: "line.3.horizontal.decrease.circle", isSelected: true)
                    IClosetChip("云端同步", systemImage: "icloud")
                } trailing: {
                    IClosetStatusBadge(title: "待清洗", style: .warning)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: IClosetTheme.Spacing.sm)], spacing: IClosetTheme.Spacing.sm) {
                    IClosetMetricCard(title: "衣物", value: "128", systemImage: "tshirt", detail: "全家衣物", status: .success)
                    IClosetMetricCard(title: "收纳点", value: "24", systemImage: "archivebox", detail: "树形位置", status: .info)
                    IClosetMetricCard(title: "待处理", value: "7", systemImage: "exclamationmark.triangle", detail: "清洗与换季", status: .warning)
                }
            }
            .padding(IClosetTheme.Spacing.lg)
        }
        .background(IClosetTheme.ColorToken.background(for: colorScheme))
    }

    private var tokenSwatches: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: IClosetTheme.Spacing.sm)], spacing: IClosetTheme.Spacing.sm) {
            swatch("背景", IClosetTheme.ColorToken.appBackground)
            swatch("表面", IClosetTheme.ColorToken.surface)
            swatch("森林", IClosetTheme.ColorToken.accentPrimary)
            swatch("天空", IClosetTheme.ColorToken.accentSecondary)
            swatch("分隔", IClosetTheme.ColorToken.divider)
            swatch("提醒", IClosetTheme.ColorToken.warning)
        }
    }

    private func swatch(_ title: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous)
                .fill(color)
                .frame(height: 44)
                .overlay {
                    RoundedRectangle(cornerRadius: IClosetTheme.Radius.sm, style: .continuous)
                        .stroke(IClosetTheme.ColorToken.divider)
                }
            Text(title)
                .font(IClosetTheme.Typography.caption)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    IClosetDesignSystemPreview()
}

#Preview("Dark") {
    IClosetDesignSystemPreview()
        .preferredColorScheme(.dark)
}

#Preview("Dynamic Type") {
    IClosetDesignSystemPreview()
        .dynamicTypeSize(.accessibility3)
}
