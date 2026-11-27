import SwiftUI
import UIKit

/// Tokens de diseño de OYE SIRI. Colores dinámicos (oscuro/claro) sin assets.
enum Tokens {

    // MARK: - Colores

    static let bg = dynamic(0x07050A, 0xF4F1F6)
    static let bgElevated = dynamic(0x0C0912, 0xFFFFFF)

    static let surface = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor(white: 1.0, alpha: 0.055) : UIColor.white
    })

    static let surfaceStrong = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark ? UIColor(white: 1.0, alpha: 0.088) : UIColor.white
    })

    static let input = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.0, alpha: 0.30)
            : UIColor(red: 23.0 / 255.0, green: 18.0 / 255.0, blue: 28.0 / 255.0, alpha: 0.055)
    })

    static let stroke = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.10)
            : UIColor(red: 23.0 / 255.0, green: 18.0 / 255.0, blue: 28.0 / 255.0, alpha: 0.10)
    })

    static let separator = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.08)
            : UIColor(red: 23.0 / 255.0, green: 18.0 / 255.0, blue: 28.0 / 255.0, alpha: 0.08)
    })

    static let bar = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 9.0 / 255.0, green: 6.0 / 255.0, blue: 13.0 / 255.0, alpha: 0.72)
            : UIColor(white: 1.0, alpha: 0.82)
    })

    static let textPrimary = dynamic(0xF6F3F8, 0x17121C)
    static let textSecondary = dynamic(0xA9A3B4, 0x5C5668)
    static let textTertiary = dynamic(0x8F8899, 0x6E6779)

    static let accent = dynamic(0xE11D2E, 0xC4142A)
    static let accentHi = dynamic(0xFF4D5E, 0xA10E22)
    static let accentDeep = dynamic(0x8E0F1E, 0x7A0A18)

    static let accentSoft = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 225.0 / 255.0, green: 29.0 / 255.0, blue: 46.0 / 255.0, alpha: 0.14)
            : UIColor(red: 196.0 / 255.0, green: 20.0 / 255.0, blue: 42.0 / 255.0, alpha: 0.10)
    })

    static let success = dynamic(0x3DDB96, 0x0E8F5C)
    static let warning = dynamic(0xF2B545, 0x8A5E00)
    static let danger = dynamic(0xFF4D5E, 0xB3142A)

    // MARK: - Degradados

    static let accentGradient = LinearGradient(
        colors: [accentHi, accent, accentDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let buttonGradient = LinearGradient(
        colors: [color(hex: 0xD31A2B), color(hex: 0x8E0F1E)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let heroBorderGradient = LinearGradient(
        colors: [accent.opacity(0.85), accentHi.opacity(0.28), stroke],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let logoGradient = LinearGradient(
        colors: [color(hex: 0xFF6A76), color(hex: 0xC4142A), color(hex: 0x7A0A18)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let wordmarkGradient = LinearGradient(
        colors: [color(hex: 0xFF7B85), accentHi, accent],
        startPoint: .leading,
        endPoint: .trailing
    )

    // MARK: - Medidas

    static let cardRadius: CGFloat = 18
    static let controlRadius: CGFloat = 12
    static let screenPadding: CGFloat = 18
    static let sectionSpacing: CGFloat = 15
    static let minTouch: CGFloat = 44

    // MARK: - Utilidades

    static func color(hex: UInt32) -> Color {
        Color(uiColor: UIColor(hex: hex))
    }

    static func dynamic(_ dark: UInt32, _ light: UInt32) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

/// Escala tipográfica basada en estilos del sistema (respeta Dynamic Type).
enum Typography {
    static let display = Font.system(.largeTitle, design: .default).weight(.heavy)
    static let screenTitle = Font.system(.title2, design: .default).weight(.bold)
    static let cardTitle = Font.system(.headline, design: .default).weight(.semibold)
    static let button = Font.system(.subheadline, design: .default).weight(.semibold)
    static let body = Font.system(.subheadline, design: .default)
    static let rowTitle = Font.system(.subheadline, design: .default).weight(.medium)
    static let caption = Font.system(.caption, design: .default)
    static let captionStrong = Font.system(.caption, design: .default).weight(.semibold)
    static let micro = Font.system(.caption2, design: .default).weight(.bold)
    static let numberLarge = Font.system(.title, design: .rounded).weight(.bold)
    static let numberMedium = Font.system(.title3, design: .rounded).weight(.bold)
    static let mono = Font.system(.caption, design: .monospaced)
}

extension UIColor {
    convenience init(hex: UInt32) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue = CGFloat(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: 1.0)
    }
}
