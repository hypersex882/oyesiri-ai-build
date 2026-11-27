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
        case .cabeza: return "Sobre la cabeza"
        case .cuello: return "Al cuello"
        case .pecho: return "Al pecho"
        case .drag: return "Arrastre del punto de mira"
        case .balasMagicas: return "Fuera del cuerpo"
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

    var systemImage: String {
        switch self {
        case .cabeza: return "target"
        case .cuello: return "person.crop.circle"
        case .pecho: return "heart"
        case .drag: return "arrow.left.and.right"
        case .balasMagicas: return "sparkles"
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

    static var machineIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafeBytes(of: &systemInfo.machine) { buffer in
            let bytes = buffer.prefix { $0 != 0 }
            return String(bytes: bytes, encoding: .utf8) ?? modelLabel
        }
    }
}

/// Pestaña Aim: preview 3D del avatar con la mira en la zona seleccionada.
/// Arriba: versión real del dispositivo (izquierda) y LIVE en verde (derecha).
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
            VStack(spacing: 14) {
                previewCard
                aimSelector
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 60)
            .padding(.bottom, 96)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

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
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Tokens.bgElevated.opacity(0.55))
            RadialGradient(
                colors: [Tokens.accent.opacity(0.18), Color.clear],
                center: .bottom,
                startRadius: 10,
                endRadius: 320
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            AimPreview3DView(aim: aim)
                .frame(maxWidth: .infinity)
                .frame(height: 430)

            HStack {
                badge("3D LIVE", icon: "cube", tint: Tokens.accentHi)
                Spacer()
                badge("CHARACTER", icon: "person.fill", tint: Tokens.textSecondary)
            }
            .padding(14)

            VStack {
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Tokens.accent)
                        .frame(width: 3, height: 11)
                    Text(aim.title.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(1.6)
                        .foregroundStyle(Tokens.textSecondary)
                    Text("· \(aim.subtitle)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }
        }
        .frame(height: 458)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1.2)
        )
        .shadow(color: Tokens.accent.opacity(0.22), radius: 26, x: 0, y: 14)
    }

    private func badge(_ text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
            Text(text)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(tint.opacity(0.10), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.30), lineWidth: 1))
    }

    // MARK: - Selector

    private var aimSelector: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(text: "AIM")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(AimType.allCases) { option in
                    chip(option)
                }
            }
            Text(aim.detail)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 1)
        }
    }

    private func chip(_ option: AimType) -> some View {
        let selected = option == aim
        return Button {
            if reduceMotion {
                aim = option
            } else {
                withAnimation(.easeOut(duration: 0.18)) { aim = option }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: option.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                Text(option.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Color.white : Tokens.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(
                selected ? AnyShapeStyle(Tokens.accentGradient) : AnyShapeStyle(Tokens.surface),
                in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Tokens.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: Tokens.minTouch)
        .accessibilityLabel("AIM \(option.title)")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }
}
