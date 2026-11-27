import SwiftUI
import UIKit

/// Icono estilo app Atajos: dos tarjetas blancas sobre un degradado azul.
struct ShortcutsGlyph: View {
    var size: CGFloat = 26

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.25, green: 0.48, blue: 1.0),
                            Color(red: 0.12, green: 0.28, blue: 0.85)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                .fill(Color.white.opacity(0.95))
                .frame(width: size * 0.42, height: size * 0.17)
                .offset(x: -size * 0.10, y: -size * 0.10)
                .rotationEffect(.degrees(-8))
            RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                .fill(Color.white.opacity(0.78))
                .frame(width: size * 0.42, height: size * 0.17)
                .offset(x: size * 0.10, y: size * 0.10)
                .rotationEffect(.degrees(8))
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.18, green: 0.38, blue: 0.95).opacity(0.45), radius: size * 0.22, x: 0, y: size * 0.10)
        .accessibilityHidden(true)
    }
}

/// Guía para crear los 3 accesos de AssistiveTouch. iOS no permite a una app
/// crear atajos automáticamente, así que el botón abre este asistente con los
/// pasos exactos y los atajos ya disponibles en la app.
struct AssistiveTouchGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var state: AppState

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    note
                    stepCards
                    setupSteps
                    voiceNote
                    actionButtons
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(AppBackground().ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(Tokens.surface, in: Circle())
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(Tokens.accent)
    }

    private var header: some View {
        HStack(spacing: 14) {
            ShortcutsGlyph(size: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text("CONTROL RÁPIDO")
                    .font(.system(size: 8, weight: .heavy))
                    .kerning(2.0)
                    .foregroundStyle(Tokens.accentHi)
                Text("AssistiveTouch")
                    .font(.system(size: 23, weight: .black))
                    .foregroundStyle(Tokens.textPrimary)
                Text("3 accesos: Abrir Free Fire · Activar · Desactivar")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var note: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.accentHi)
                .padding(.top, 1)
            Text("iOS no permite crear atajos automáticamente desde otra app. Crea estos 3 accesos una sola vez; después los tendrás en el menú de AssistiveTouch.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private var stepCards: some View {
        VStack(spacing: 9) {
            guideCard(
                number: "01",
                icon: "gamecontroller.fill",
                title: "Abrir Free Fire",
                detail: "Atajos → Abrir app → Free Fire.",
                tint: Color(red: 0.40, green: 0.78, blue: 0.48)
            )
            guideCard(
                number: "02",
                icon: "bolt.fill",
                title: "Activar parches",
                detail: "Atajos → JARVIS → Activar parches.",
                tint: Tokens.accentHi
            )
            guideCard(
                number: "03",
                icon: "bolt.slash.fill",
                title: "Desactivar parches",
                detail: "Atajos → JARVIS → Desactivar parches.",
                tint: Tokens.warning
            )
        }
    }

    private func guideCard(
        number: String,
        icon: String,
        title: String,
        detail: String,
        tint: Color
    ) -> some View {
        HStack(spacing: 12) {
            Text(number)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(tint)
                .frame(width: 26)
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Tokens.textPrimary)
                Text(detail)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Tokens.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Tokens.textTertiary)
        }
        .padding(12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private var setupSteps: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "AÑADIR A ASSISTIVETOUCH")
            stepLine("1", "Abre Atajos y crea los 3 atajos de las tarjetas de arriba.")
            stepLine("2", "Ajustes → Accesibilidad → Toque → AssistiveTouch.")
            stepLine("3", "Menú personalizado → añade los 3 atajos.")
        }
    }

    private func stepLine(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text(number)
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .foregroundStyle(Color.white)
                .frame(width: 17, height: 17)
                .background(accent, in: Circle())
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var voiceNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.success)
            Text("JARVIS confirmará por voz cuando active o desactive los parches.")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Tokens.textSecondary)
        }
        .padding(12)
        .background(Tokens.success.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var actionButtons: some View {
        VStack(spacing: 9) {
            Button {
                open("shortcuts://")
            } label: {
                HStack(spacing: 8) {
                    ShortcutsGlyph(size: 21)
                    Text("Abrir Atajos")
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.24, green: 0.45, blue: 1.0), Color(red: 0.10, green: 0.25, blue: 0.78)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                )
            }
            .buttonStyle(.plain)

            Button {
                open(UIApplication.openSettingsURLString)
            } label: {
                HStack {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Abrir Ajustes")
                        .font(.system(size: 12, weight: .bold))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(Tokens.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Tokens.stroke, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button {
                UIPasteboard.general.string = """
                JARVIS · AssistiveTouch
                1) Abrir Free Fire: Atajos → Abrir app → Free Fire.
                2) Activar: Atajos → JARVIS → Activar parches.
                3) Desactivar: Atajos → JARVIS → Desactivar parches.
                4) Ajustes → Accesibilidad → Toque → AssistiveTouch → Menú personalizado → añadir los 3.
                """
                state.showToast("Guía copiada", style: .success)
            } label: {
                Text("Copiar guía")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }

    private func open(_ string: String) {
        guard let url = URL(string: string) else { return }
        UIApplication.shared.open(url)
    }
}
