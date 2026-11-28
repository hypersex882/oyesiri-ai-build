import SwiftUI
import UIKit

/// Bloquea la app cuando el servidor exige una actualización.
struct UpdateRequiredView: View {
    @EnvironmentObject private var state: AppState
    let info: AppUpdateInfo

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 26)
                    BrandMark(size: 74)
                    VStack(spacing: 6) {
                        Text("ACTUALIZACIÓN REQUERIDA")
                            .font(.system(size: 9, weight: .heavy))
                            .kerning(2.4)
                            .foregroundStyle(Tokens.accentHi)
                        Text("JARVIS necesita una\nversión nueva")
                            .font(.system(size: 27, weight: .black))
                            .foregroundStyle(Tokens.textPrimary)
                            .multilineTextAlignment(.center)
                    }
                    VStack(spacing: 6) {
                        HStack {
                            Text("INSTALADA")
                                .font(.system(size: 7, weight: .heavy))
                                .kerning(1.4)
                                .foregroundStyle(Tokens.textTertiary)
                            Spacer()
                            Text(AppVersion.text)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(Tokens.textSecondary)
                        }
                        HStack {
                            Text("DISPONIBLE")
                                .font(.system(size: 7, weight: .heavy))
                                .kerning(1.4)
                                .foregroundStyle(Tokens.textTertiary)
                            Spacer()
                            Text(info.latestLabel)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(Tokens.success)
                        }
                    }
                    .padding(14)
                    .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Tokens.stroke, lineWidth: 1)
                    )

                    if !info.notes.isEmpty {
                        Text(info.notes)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Tokens.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }

                    Button {
                        openDownload()
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                            Text(info.hasDownload ? "Descargar actualización" : "Enlace no disponible")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            info.hasDownload
                                ? AnyShapeStyle(LinearGradient(colors: [accent, Color(red: 1, green: 0.36, blue: 0.42)], startPoint: .leading, endPoint: .trailing))
                                : AnyShapeStyle(Tokens.surface),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!info.hasDownload)

                    Button {
                        Task { await state.checkForUpdate() }
                    } label: {
                        Label("Volver a comprobar", systemImage: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Tokens.textSecondary)
                    }
                    .buttonStyle(.plain)

                    Text("Descarga el archivo .ipa y fírmalo con ESign o GBox. Después de instalar, vuelve a abrir JARVIS.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.textTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                    Spacer(minLength: 20)
                }
                .padding(.horizontal, 24)
            }
        }
        .tint(Tokens.accent)
        .accessibilityElement(children: .contain)
    }

    private func openDownload() {
        guard let url = URL(string: info.downloadURL),
              url.scheme == "https" else { return }
        UIApplication.shared.open(url)
    }
}

/// Aviso no bloqueante cuando hay una actualización disponible.
struct UpdateAvailableBanner: View {
    @EnvironmentObject private var state: AppState
    let info: AppUpdateInfo

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Tokens.accentHi)
            VStack(alignment: .leading, spacing: 1) {
                Text("Nueva versión de JARVIS")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Tokens.textPrimary)
                Text(info.latestLabel)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(Tokens.textSecondary)
            }
            Spacer(minLength: 4)
            Button {
                if let url = URL(string: info.downloadURL), url.scheme == "https" {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Actualizar")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Tokens.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!info.hasDownload)
            Button {
                state.dismissAvailableUpdate()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Tokens.textTertiary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Tokens.surface.opacity(0.97))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Tokens.accent.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 6)
    }
}


/// Bloqueo total cuando la integridad local/remota falla.
struct SecurityBlockView: View {
    @EnvironmentObject private var state: AppState
    let message: String

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 18) {
                Spacer()
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(Tokens.accentHi)
                VStack(spacing: 6) {
                    Text("BLOQUEO DE SEGURIDAD")
                        .font(.system(size: 9, weight: .heavy))
                        .kerning(2.4)
                        .foregroundStyle(Tokens.accentHi)
                    Text("JARVIS no puede continuar")
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(Tokens.textPrimary)
                        .multilineTextAlignment(.center)
                }
                Text(message)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 26)
                Button {
                    Task {
                        await state.checkRemoteManifest()
                        await state.checkForUpdate()
                    }
                } label: {
                    Label("Volver a comprobar", systemImage: "arrow.clockwise")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .background(Tokens.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
        .tint(Tokens.accent)
    }
}
