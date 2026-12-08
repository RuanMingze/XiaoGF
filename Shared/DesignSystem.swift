import SwiftUI

/* 视觉令牌集中在这里：颜色按主题切换，圆角、间距、字号统一。
   页面里不写死数值，换主题只是换一个 Theme 实例。 */
struct Theme {
    let name: ThemeName
    let background: Color
    let backgroundDeep: Color
    let surface: Color
    let ink: Color
    let inkSecondary: Color
    let inkTertiary: Color
    let accent: Color
    let accentInk: Color
    let warn: Color
    let line: Color
    let onAccent: Color

    static func of(_ name: ThemeName) -> Theme {
        switch name {
        case .paper:
            return Theme(
                name: .paper,
                background: Color(hex: 0xF3EDE0),
                backgroundDeep: Color(hex: 0xE7DFCE),
                surface: Color(hex: 0xFBF8F1),
                ink: Color(hex: 0x1C2A22),
                inkSecondary: Color(hex: 0x4A5A50),
                inkTertiary: Color(hex: 0x7A8579),
                accent: Color(hex: 0x2F6B52),
                accentInk: Color(hex: 0x1F4C3A),
                warn: Color(hex: 0xC4552B),
                line: Color(hex: 0xD8CFBC),
                onAccent: Color(hex: 0xF7F3E8)
            )
        case .bright:
            return Theme(
                name: .bright,
                background: Color(hex: 0xFBF8F1),
                backgroundDeep: Color(hex: 0xF0EBDF),
                surface: Color.white,
                ink: Color(hex: 0x18241D),
                inkSecondary: Color(hex: 0x44524A),
                inkTertiary: Color(hex: 0x6E7A70),
                accent: Color(hex: 0x2E6B52),
                accentInk: Color(hex: 0x1C4A38),
                warn: Color(hex: 0xBF4F27),
                line: Color(hex: 0xE2DCCD),
                onAccent: Color.white
            )
        case .dark:
            return Theme(
                name: .dark,
                background: Color(hex: 0x14120F),
                backgroundDeep: Color(hex: 0x0C0B09),
                surface: Color(hex: 0x1E1C19),
                ink: Color(hex: 0xF1ECE1),
                inkSecondary: Color(hex: 0xB8B3A7),
                inkTertiary: Color(hex: 0x807C73),
                accent: Color(hex: 0x6FB48D),
                accentInk: Color(hex: 0x9FD3B5),
                warn: Color(hex: 0xE08A62),
                line: Color(hex: 0x35322D),
                onAccent: Color(hex: 0x10201A)
            )
        }
    }
}

enum Metric {
    static let radiusSmall: CGFloat = 12
    static let radiusMedium: CGFloat = 18
    static let radiusLarge: CGFloat = 26
    static let gutter: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let rowSpacing: CGFloat = 10
    static let sectionSpacing: CGFloat = 22
}

extension Font {
    static func xgf(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

/// 主题走 EnvironmentObject 之外的轻量注入：只有 Tab 数量级的视图会读它，
/// 用 environment(\.theme, ...) 比再挂一个 ObservableObject 更省。
private struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = .of(.paper)
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

struct PointTint {
    static func color(for points: Int, theme: Theme) -> Color {
        if points > 0 { return theme.accent }
        if points < 0 { return theme.warn }
        return theme.inkTertiary
    }

    static func label(for points: Int) -> String {
        points > 0 ? "+\(points)" : "\(points)"
    }
}
