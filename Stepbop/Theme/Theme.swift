import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Brand palette from `src/styles.css` (release/pilot-1a). Night is the "Lights Low" look.
struct Palette: Equatable {
    let background: Color
    let surface: Color
    let line: Color
    let ink: Color
    let inkSoft: Color
    let accent: Color
    let primary: Color
    let primaryText: Color
    let play: Color
    let playText: Color
    let sparkle: Color
    let isNight: Bool

    static let day = Palette(
        background: Color(hex: 0xFBF6EE), // cream / paper
        surface: Color(hex: 0xF3EADB), // oat
        line: Color(hex: 0xE4D8C6),
        ink: Color(hex: 0x2A2238),
        inkSoft: Color(hex: 0x6B6177),
        accent: Color(hex: 0xE2603D), // coral
        primary: Color(hex: 0xB8432A), // coral-deep
        primaryText: .white,
        play: Color(hex: 0xE2603D),
        playText: .white,
        sparkle: Color(hex: 0xFFC94D),
        isNight: false
    )

    static let night = Palette(
        background: Color(hex: 0x1D1B3A), // night
        surface: Color(hex: 0x2B2856),
        line: Color(hex: 0x3B3770),
        ink: Color(hex: 0xF4EEDF), // moonlight
        inkSoft: Color(hex: 0xB4ADD6), // dusk
        accent: Color(hex: 0xE98A6E), // ember
        primary: Color(hex: 0xF6D98B), // moon-butter
        primaryText: Color(hex: 0x1D1B3A),
        play: Color(hex: 0xF6D98B),
        playText: Color(hex: 0x1D1B3A),
        sparkle: Color(hex: 0xF6D98B),
        isNight: true
    )

    /// Lock screens are always dark, whatever the time.
    static let lockScreenTop = Color(hex: 0x2B2856)
    static let lockScreenBottom = Color(hex: 0x1D1B3A)
    static let moonlight = Color(hex: 0xF4EEDF)
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.day
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

/// Fraunces Semibold for display (never below 20 pt), Figtree for everything else. Both bundled, OFL.
enum BrandFont {
    static func display(_ size: CGFloat) -> Font {
        .custom("Fraunces-Semibold", size: max(size, 20), relativeTo: size >= 28 ? .largeTitle : .title2)
    }

    static func body(_ size: CGFloat = 17, weight: Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.postScriptName, size: size, relativeTo: style)
    }

    enum Weight {
        case regular, medium, semibold, bold
        var postScriptName: String {
            switch self {
            case .regular: "Figtree-Regular"
            case .medium: "Figtree-Medium"
            case .semibold: "Figtree-SemiBold"
            case .bold: "Figtree-Bold"
            }
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(BrandFont.body(18, weight: .semibold, relativeTo: .headline))
            .foregroundStyle(palette.primaryText)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(palette.primary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(BrandFont.body(17, weight: .medium))
            .foregroundStyle(palette.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(palette.line, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
