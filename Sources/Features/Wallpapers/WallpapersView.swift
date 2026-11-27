import Foundation
import SwiftUI
import PhotosUI
import UIKit

/// Pestaña Fondos: galería 2 columnas, importación real con PhotosPicker y
/// detalle/instalación simulada.
struct WallpapersView: View {
    @EnvironmentObject private var state: AppState
    @State private var photoItem: PhotosPickerItem?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.sectionSpacing) {
                header
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(state.wallpapers) { package in
                        tile(package)
                    }
                    importTile
                }
                if state.installedWallpaperCount > 0 {
                    SecondaryButton("Restaurar fondos instalados", systemImage: "arrow.uturn.backward") {
                        state.restoreWallpapers()
                    }
                }
                footer
            }
            .padding(.horizontal, Tokens.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .scrollIndicators(.hidden)
        .onChange(of: photoItem) { _, newItem in
            guard let newItem = newItem else { return }
            loadPhoto(newItem)
        }
    }

    // MARK: - Cabecera

    private var header: some View {
        ScreenHeader(title: "Fondos", subtitle: subtitle) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Importar imagen")
        }
    }

    private var subtitle: String {
        "\(state.wallpapers.count) paquetes · \(state.installedWallpaperCount) instalados"
    }

    // MARK: - Tarjetas

    private func tile(_ package: WallpaperPackage) -> some View {
        Button {
            state.present(.wallpaperDetail(package.id))
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                ZStack(alignment: .topLeading) {
                    WallpaperArtwork(package: package)
                    Text("HOLO")
                        .font(.system(size: 8.5, weight: .heavy))
                        .kerning(0.6)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(8)
                    if package.installed {
                        VStack {
                            Spacer(minLength: 0)
                            HStack {
                                Spacer(minLength: 0)
                                installedBadge
                            }
                        }
                        .padding(8)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 188)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Tokens.stroke, lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(package.name)
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                    Text("\(package.variants) variantes · \(Formatting.bytes(package.bytes))")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var installedBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .heavy))
            Text("Instalado")
                .font(.system(size: 8.5, weight: .bold))
        }
        .foregroundStyle(Tokens.color(hex: 0x04140C))
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Tokens.success.opacity(0.92), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var importTile: some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Tokens.accentHi)
                Text("Importar imagen")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                Text("JPG o PNG")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Tokens.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 188)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Tokens.stroke, style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
            )
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Importar imagen de la fototeca")
    }

    // MARK: - Importación

    private func loadPhoto(_ item: PhotosPickerItem) {
        Task {
            let loadedData = try? await item.loadTransferable(type: Data.self)
            guard let data = loadedData, let image = UIImage(data: data) else {
                await MainActor.run {
                    state.showToast("No se pudo leer la imagen", style: .error)
                }
                return
            }
            await MainActor.run {
                state.importWallpaper(image: image)
            }
        }
    }

    private var footer: some View {
        Text("Previews abstractas propias y fotos importadas por ti. Nada se instala en el sistema desde esta demo.")
            .font(Typography.caption)
            .foregroundStyle(Tokens.textTertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}
