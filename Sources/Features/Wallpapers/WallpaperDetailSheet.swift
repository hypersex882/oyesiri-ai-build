import Foundation
import SwiftUI

/// Detalle de fondo: preview grande, instalación/restauración simulada.
struct WallpaperDetailSheet: View {
    let wallpaperID: UUID
    @EnvironmentObject private var state: AppState

    private var package: WallpaperPackage? {
        state.wallpapers.first(where: { $0.id == wallpaperID })
    }

    private var isInstalling: Bool {
        state.installingWallpaperID == wallpaperID
    }

    var body: some View {
        SheetShell(title: package?.name ?? "Fondo", onClose: { state.dismissSheet() }) {
            if let package = package {
                WallpaperArtwork(package: package)
                    .frame(maxWidth: .infinity)
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Tokens.stroke, lineWidth: 1)
                    )

                HStack(spacing: 8) {
                    StatusPill(
                        text: package.installed ? "Instalado" : "HOLO",
                        kind: package.installed ? .ok : .accent
                    )
                    Spacer(minLength: 6)
                    Text("\(package.variants) variantes · \(Formatting.bytes(package.bytes))")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                }

                Text(package.summary)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if isInstalling {
                    ProgressBar(value: state.wallpaperProgress)
                    HStack {
                        Text("Instalando…")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                        Spacer()
                        Text(Formatting.percent(state.wallpaperProgress))
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(Tokens.textSecondary)
                    }
                }

                HStack(spacing: 9) {
                    if package.installed {
                        SecondaryButton("Restaurar", systemImage: "arrow.uturn.backward") {
                            state.restoreWallpapers()
                        }
                        .disabled(isInstalling)
                    } else {
                        PrimaryButton("Instalar", systemImage: "square.and.arrow.down") {
                            state.installWallpaper(package)
                        }
                        .disabled(isInstalling)
                    }
                    SecondaryButton("Cerrar") {
                        state.dismissSheet()
                    }
                }

                Text("La instalación es simulada: no se toca PosterBoard ni el sistema.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Este fondo ya no existe en la demo.")
                    .font(Typography.body)
                    .foregroundStyle(Tokens.textSecondary)
            }
        }
    }
}
