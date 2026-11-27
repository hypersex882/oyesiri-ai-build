import SwiftUI

enum PillKind {
    case ok
    case warn
    case off
    case bad
    case accent
    case muted

    var foreground: Color {
        switch self {
        case .ok: return Tokens.success
        case .warn: return Tokens.warning
        case .off: return Tokens.textTertiary
        case .bad: return Tokens.danger
        case .accent: return Tokens.accentHi
        case .muted: return Tokens.textSecondary
        }
    }

    var background: Color {
        switch self {
        case .ok: return Tokens.success.opacity(0.12)
        case .warn: return Tokens.warning.opacity(0.12)
        case .off: return Tokens.surface
        case .bad: return Tokens.danger.opacity(0.12)
        case .accent: return Tokens.accentSoft
        case .muted: return Tokens.surface
        }
    }
}

/// Píldora de estado: borde y tinte del color semántico.
struct StatusPill: View {
    let text: String
    var kind: PillKind = .muted

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(kind.foreground)
                .frame(width: 5, height: 5)
            Text(text.uppercased())
                .font(Typography.micro)
                .kerning(0.8)
                .foregroundStyle(kind.foreground)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(kind.background, in: Capsule())
        .overlay(Capsule().strokeBorder(kind.foreground.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
