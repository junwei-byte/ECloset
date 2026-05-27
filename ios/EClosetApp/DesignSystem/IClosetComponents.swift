import SwiftUI

enum IClosetGlassProminence {
    case regular
    case prominent
}

struct IClosetGlassSurface<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    private let cornerRadius: CGFloat
    private let isInteractive: Bool
    private let prominence: IClosetGlassProminence
    private let content: Content

    init(
        cornerRadius: CGFloat = IClosetTheme.Radius.md,
        prominence: IClosetGlassProminence = .regular,
        isInteractive: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.prominence = prominence
        self.isInteractive = isInteractive
        self.content = content()
    }

    var body: some View {
        content
            .background {
                fallbackBackground
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .modifier(IClosetNativeGlassModifier(cornerRadius: cornerRadius, prominence: prominence, isInteractive: isInteractive))
    }

    @ViewBuilder
    private var fallbackBackground: some View {
        if prominence == .prominent {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(IClosetTheme.ColorToken.accentPrimary.opacity(colorScheme == .dark ? 0.42 : 0.16))
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.thinMaterial)
        }
    }
}

private struct IClosetNativeGlassModifier: ViewModifier {
    let cornerRadius: CGFloat
    let prominence: IClosetGlassProminence
    let isInteractive: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            switch prominence {
            case .regular:
                if isInteractive {
                    content.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
                } else {
                    content.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
                }
            case .prominent:
                if isInteractive {
                    content.glassEffect(.regular.tint(IClosetTheme.ColorToken.accentPrimary).interactive(), in: .rect(cornerRadius: cornerRadius))
                } else {
                    content.glassEffect(.regular.tint(IClosetTheme.ColorToken.accentPrimary), in: .rect(cornerRadius: cornerRadius))
                }
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

struct IClosetButton: View {
    enum Variant {
        case primary
        case secondary
        case quiet
        case destructive
    }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let systemImage: String?
    let variant: Variant
    var isLoading: Bool
    let action: () -> Void

    init(
        _ title: String,
        systemImage: String? = nil,
        variant: Variant = .primary,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: IClosetTheme.Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: IClosetTheme.IconSize.sm, weight: .semibold))
                }

                Text(title)
                    .font(IClosetTheme.Typography.label)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(minHeight: 44)
            .frame(maxWidth: variant == .quiet ? nil : .infinity)
            .padding(.horizontal, IClosetTheme.Spacing.md)
            .foregroundStyle(foregroundColor)
            .contentShape(RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLoading || !isEnabled)
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(borderColor)
        }
        .opacity(isEnabled ? 1 : 0.48)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isLoading)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var background: some View {
        switch variant {
        case .primary:
            IClosetGlassSurface(cornerRadius: IClosetTheme.Radius.md, prominence: .prominent, isInteractive: true) {
                IClosetTheme.ColorToken.accentPrimary.opacity(0.92)
            }
        case .secondary:
            IClosetGlassSurface(cornerRadius: IClosetTheme.Radius.md, isInteractive: true) {
                Color.clear
            }
        case .quiet:
            IClosetTheme.ColorToken.surfaceMuted.opacity(0.65)
        case .destructive:
            IClosetTheme.ColorToken.error.opacity(0.12)
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary:
            .white
        case .destructive:
            IClosetTheme.ColorToken.error
        case .secondary, .quiet:
            IClosetTheme.ColorToken.primaryText(for: colorScheme)
        }
    }

    private var borderColor: Color {
        switch variant {
        case .primary:
            IClosetTheme.ColorToken.accentPrimary.opacity(0.28)
        case .destructive:
            IClosetTheme.ColorToken.error.opacity(0.28)
        case .secondary, .quiet:
            IClosetTheme.ColorToken.divider
        }
    }
}

struct IClosetChip: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    var systemImage: String?
    var isSelected: Bool
    var isEnabled: Bool
    var usesGlass: Bool

    init(
        _ title: String,
        systemImage: String? = nil,
        isSelected: Bool = false,
        isEnabled: Bool = true,
        usesGlass: Bool = true
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.usesGlass = usesGlass
    }

    var body: some View {
        HStack(spacing: IClosetTheme.Spacing.xxs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: IClosetTheme.IconSize.sm, weight: .medium))
            }
            Text(title)
                .font(IClosetTheme.Typography.caption)
                .lineLimit(1)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, IClosetTheme.Spacing.sm)
        .foregroundStyle(isSelected ? IClosetTheme.ColorToken.accentPrimary : IClosetTheme.ColorToken.secondaryText(for: colorScheme))
        .background(chipBackground)
        .clipShape(Capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .stroke(isSelected ? IClosetTheme.ColorToken.accentPrimary.opacity(0.36) : IClosetTheme.ColorToken.divider)
        }
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private var chipBackground: some View {
        if usesGlass {
            IClosetGlassSurface(cornerRadius: IClosetTheme.Radius.pill, prominence: isSelected ? .prominent : .regular, isInteractive: true) {
                Color.clear
            }
        } else {
            (isSelected ? IClosetTheme.ColorToken.accentPrimary.opacity(0.12) : IClosetTheme.ColorToken.surfaceMuted)
        }
    }
}

struct IClosetStatusBadge: View {
    let title: String
    let style: IClosetStatusStyle

    var body: some View {
        HStack(spacing: IClosetTheme.Spacing.xxs) {
            Image(systemName: style.symbolName)
                .font(.system(size: IClosetTheme.IconSize.sm, weight: .medium))
            Text(title)
                .font(IClosetTheme.Typography.caption)
                .lineLimit(1)
        }
        .frame(minHeight: 28)
        .padding(.horizontal, IClosetTheme.Spacing.xs)
        .foregroundStyle(style.tint)
        .background(style.tint.opacity(0.12), in: Capsule(style: .continuous))
        .accessibilityLabel(title)
    }
}

struct IClosetMetricCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let value: String
    var systemImage: String?
    var detail: String?
    var status: IClosetStatusStyle

    init(
        title: String,
        value: String,
        systemImage: String? = nil,
        detail: String? = nil,
        status: IClosetStatusStyle = .neutral
    ) {
        self.title = title
        self.value = value
        self.systemImage = systemImage
        self.detail = detail
        self.status = status
    }

    var body: some View {
        VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xs) {
            HStack(spacing: IClosetTheme.Spacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: IClosetTheme.IconSize.sm, weight: .semibold))
                        .foregroundStyle(status.tint)
                }
                Text(title)
                    .font(IClosetTheme.Typography.caption)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
            }

            Text(value)
                .font(.title2.weight(.semibold))
                .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            if let detail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                    .lineLimit(2)
            }
        }
        .padding(IClosetTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IClosetTheme.ColorToken.surface(for: colorScheme), in: RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: IClosetTheme.Radius.md, style: .continuous)
                .stroke(IClosetTheme.ColorToken.divider)
        }
        .accessibilityElement(children: .combine)
    }
}

struct IClosetSectionHeader<Action: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    var subtitle: String?
    @ViewBuilder var action: Action

    init(title: String, subtitle: String? = nil, @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.title = title
        self.subtitle = subtitle
        self.action = action()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: IClosetTheme.Spacing.md) {
            VStack(alignment: .leading, spacing: IClosetTheme.Spacing.xxs) {
                Text(title)
                    .font(IClosetTheme.Typography.heading)
                    .foregroundStyle(IClosetTheme.ColorToken.primaryText(for: colorScheme))
                if let subtitle {
                    Text(subtitle)
                        .font(IClosetTheme.Typography.caption)
                        .foregroundStyle(IClosetTheme.ColorToken.secondaryText(for: colorScheme))
                }
            }

            Spacer(minLength: IClosetTheme.Spacing.md)
            action
        }
        .accessibilityElement(children: .combine)
    }
}

struct IClosetGlassToolbar<Leading: View, Center: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var center: Center
    @ViewBuilder var trailing: Trailing

    init(
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder center: () -> Center,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.leading = leading()
        self.center = center()
        self.trailing = trailing()
    }

    var body: some View {
        IClosetGlassSurface(cornerRadius: IClosetTheme.Radius.lg, isInteractive: true) {
            HStack(spacing: IClosetTheme.Spacing.sm) {
                leading
                center
                Spacer(minLength: IClosetTheme.Spacing.sm)
                trailing
            }
            .padding(IClosetTheme.Spacing.sm)
            .frame(minHeight: 44)
        }
        .accessibilityElement(children: .contain)
    }
}
