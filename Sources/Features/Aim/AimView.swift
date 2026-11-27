import Foundation
import SwiftUI
import UIKit

/// Tipos de AIM (los mismos del Estudio: cabeza, cuello, pecho, drag y balas mágicas).
enum AimType: String, CaseIterable, Identifiable {
    case cabeza
    case cuello
    case pecho
    case drag
    case balasMagicas = "balas_magicas"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cabeza: return "Cabeza"
        case .cuello: return "Cuello"
        case .pecho: return "Pecho"
        case .drag: return "Drag"
        case .balasMagicas: return "Balas mágicas"
        }
    }

    var subtitle: String {
        switch self {
        case .cabeza: return "sobre la cabeza"
        case .cuello: return "al cuello"
        case .pecho: return "al pecho"
        case .drag: return "arrastre del punto de mira"
        case .balasMagicas: return "fuera del cuerpo"
        }
    }

    var detail: String {
        switch self {
        case .cabeza: return "El punto de mira se coloca por encima de la cabeza real del avatar."
        case .cuello: return "El punto de mira cae en el cuello, a la altura de la cabeza real."
        case .pecho: return "El punto de mira apunta al pecho, entre la columna y el cuello."
        case .drag: return "El punto de mira se arrastra de lado a lado, como el aim drag del juego."
        case .balasMagicas: return "El hueso falso sale del cuerpo: las balas buscan al objetivo."
        }
    }
}

/// Versión real del dispositivo (no mock).
enum RealDevice {
    static var modelLabel: String {
        UIDevice.current.model
    }

    static var systemVersion: String {
        UIDevice.current.systemVersion
    }

    static var systemLine: String {
        "iOS \(systemVersion)"
    }
}

/// Pestaña Aim: personaje 3D real (de frente, levitando, con partículas) y
/// los checks AIM al lado, como en el ejemplo del dueño.
/// Esquinas: versión real del dispositivo (izquierda) y LIVE en verde (derecha).
struct AimView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var aim: AimType = AimView.launchAim

    /// Estado inicial por argumento (capturas automaticas): -aim cabeza|cuello|pecho|drag|balas_magicas
    private static var launchAim: AimType {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-aim"),
           index + 1 < args.count,
           let value = AimType(rawValue: args[index + 1]) {
            return value
        }
        return .cabeza
    }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        previewCard
                        zoneColumn
                    }
                    caption
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Tokens.screenPadding)
                .padding(.top, 58)
                .padding(.bottom, 96)
                .frame(maxWidth: .infinity)
            }
            corners
        }
    }

    // MARK: - Esquinas

    private var corners: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(RealDevice.modelLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.textPrimary)
                Text(RealDevice.systemLine)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Tokens.textSecondary)
            }
            Spacer()
            livePill
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
    }

    private var livePill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Tokens.success)
                .frame(width: 7, height: 7)
                .shadow(color: Tokens.success.opacity(0.9), radius: 5)
            Text("LIVE")
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.6)
                .foregroundStyle(Tokens.success)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Tokens.success.opacity(0.10), in: Capsule())
        .overlay(Capsule().strokeBorder(Tokens.success.opacity(0.35), lineWidth: 1))
        .accessibilityLabel("Estado LIVE")
    }

    // MARK: - Preview

    private var previewCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.bgElevated.opacity(0.62))
            RadialGradient(
                colors: [Tokens.accent.opacity(0.20), Color.clear],
                center: .bottom,
                startRadius: 12,
                endRadius: 280
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            AimPreview3DView(aim: aim)
                .frame(maxWidth: .infinity)
                .frame(height: 440)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            HStack {
                badge("3D LIVE", icon: "cube", tint: Tokens.accentHi)
                Spacer()
                badge("CHARACTER", icon: "person.fill", tint: Tokens.textSecondary)
            }
            .padding(10)

            VStack {
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Tokens.accent)
                        .frame(width: 3, height: 10)
                    Text(aim.title.uppercased())
                        .font(.system(size: 9, weight: .heavy))
                        .kerning(1.3)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        }
        .frame(height: 452)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1.2)
        )
        .shadow(color: Tokens.accent.opacity(0.22), radius: 24, x: 0, y: 14)
    }

    private func badge(_ text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .bold))
            Text(text)
                .font(.system(size: 8.5, weight: .heavy))
                .kerning(1.0)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 4.5)
        .background(tint.opacity(0.10), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.30), lineWidth: 1))
    }

    // MARK: - Checks al lado

    private var zoneColumn: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("AIM")
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.6)
                .foregroundStyle(Tokens.textTertiary)
                .padding(.leading, 2)
                .padding(.bottom, 1)

            ForEach(AimType.allCases) { option in
                zoneRow(option)
            }
            Spacer(minLength: 0)
        }
        .frame(width: 118, alignment: .top)
        .padding(.top, 6)
    }

    private func zoneRow(_ option: AimType) -> some View {
        let selected = option == aim
        return Button {
            if reduceMotion {
                aim = option
            } else {
                withAnimation(.easeOut(duration: 0.16)) { aim = option }
            }
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .strokeBorder(selected ? Tokens.accentHi : Tokens.stroke, lineWidth: 1.4)
                        .frame(width: 17, height: 17)
                    if selected {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(Tokens.accentHi)
                            .frame(width: 9, height: 9)
                    }
                }
                Text(option.title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(selected ? Tokens.textPrimary : Tokens.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? Tokens.accentSoft : Tokens.surface,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Tokens.accent.opacity(0.35) : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityLabel("AIM \(option.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }

    // MARK: - Pie

    private var caption: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tokens.textTertiary)
                .padding(.top, 1)
            Text(aim.detail)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
    }
}
