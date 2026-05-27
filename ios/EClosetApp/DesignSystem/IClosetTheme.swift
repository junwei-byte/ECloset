import SwiftUI

enum IClosetTheme {
    enum ColorToken {
        static let appBackground = Color(hex: 0xF7F4EE)
        static let surface = Color(hex: 0xFFFFFF)
        static let surfaceMuted = Color(hex: 0xEEF3ED)
        static let primaryInk = Color(hex: 0x1C2B26)
        static let secondaryInk = Color(hex: 0x5E6B64)
        static let divider = Color(hex: 0xD9E1D7)
        static let accentPrimary = Color(hex: 0x1F5B45)
        static let accentSecondary = Color(hex: 0x87B9D6)
        static let warning = Color(hex: 0xB96F55)
        static let error = Color(hex: 0xB42318)
        static let success = Color(hex: 0x3E7A57)
        static let darkBackground = Color(hex: 0x101613)
        static let darkSurface = Color(hex: 0x17211D)
        static let darkInk = Color(hex: 0xEFF5EF)

        static func background(for colorScheme: ColorScheme) -> Color {
            colorScheme == .dark ? darkBackground : appBackground
        }

        static func surface(for colorScheme: ColorScheme) -> Color {
            colorScheme == .dark ? darkSurface : surface
        }

        static func primaryText(for colorScheme: ColorScheme) -> Color {
            colorScheme == .dark ? darkInk : primaryInk
        }

        static func secondaryText(for colorScheme: ColorScheme) -> Color {
            colorScheme == .dark ? Color(hex: 0xB8C5BD) : secondaryInk
        }
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum Radius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 18
        static let pill: CGFloat = 999
    }

    enum IconSize {
        static let sm: CGFloat = 16
        static let md: CGFloat = 20
        static let lg: CGFloat = 28
    }

    enum Typography {
        static let display = Font.largeTitle.weight(.bold)
        static let heading = Font.title3.weight(.semibold)
        static let body = Font.body
        static let label = Font.subheadline.weight(.medium)
        static let caption = Font.caption.weight(.medium)
    }

    enum Divider {
        static let width: CGFloat = 1
        static let color = ColorToken.divider
    }
}

enum IClosetStatusStyle: CaseIterable {
    case success
    case info
    case warning
    case error
    case neutral

    var tint: Color {
        switch self {
        case .success: IClosetTheme.ColorToken.success
        case .info: IClosetTheme.ColorToken.accentSecondary
        case .warning: IClosetTheme.ColorToken.warning
        case .error: IClosetTheme.ColorToken.error
        case .neutral: IClosetTheme.ColorToken.secondaryInk
        }
    }

    var symbolName: String {
        switch self {
        case .success: "checkmark.circle"
        case .info: "info.circle"
        case .warning: "exclamationmark.triangle"
        case .error: "xmark.octagon"
        case .neutral: "circle"
        }
    }
}

extension Color {
    init(hex: UInt, opacity: Double = 1) {
        let red = Double((hex & 0xFF0000) >> 16) / 255
        let green = Double((hex & 0x00FF00) >> 8) / 255
        let blue = Double(hex & 0x0000FF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

