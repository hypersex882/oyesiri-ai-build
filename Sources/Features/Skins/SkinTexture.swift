import Foundation
import SwiftUI
import UIKit

/// Texturas reales que trae la IPA original (TexturePreviews).
/// Son capturas/preview del resultado: no son atlas UV del modelo OBJ.
struct SkinTexture: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let detail: String
    let imageName: String
    let targetFileName: String
}

enum SkinTextureCatalog {
    static let all: [SkinTexture] = [
        SkinTexture(
            id: "sakura",
            title: "Sakura & Hip Hop",
            subtitle: "TEXTURE · DIMITRI",
            detail: "Textura Sakura + HipHop. Para usarla debes entrar al juego y descargar todos los paquetes de personajes. Esta textura es del personaje Dimitri.",
            imageName: "texture_sakura",
            targetFileName: "optionalab_avatar_38.OGKQHD4lBsPTBXw2QMHH3pwjUpE~3D"
        ),
        SkinTexture(
            id: "mordekai",
            title: "Textura Mordekai",
            subtitle: "TEXTURE · ALOK RENACIDO",
            detail: "Textura Mordekai. Para usarla debes entrar al juego y descargar todos los paquetes de personajes. Esta textura es del personaje Alok Renacido.",
            imageName: "texture_mordekai",
            targetFileName: "optionalab_avatar_66.1GZrX1l5Sm~2FgqXYqB7dDyULWdn4~3D"
        ),
        SkinTexture(
            id: "spiderman",
            title: "Textura Spiderman",
            subtitle: "TEXTURE · EXCLUSIVA",
            detail: "Textura Spiderman. Para usarla debes entrar al juego y descargar todos los paquetes de personajes.",
            imageName: "texture_spiderman",
            targetFileName: ""
        ),
        SkinTexture(
            id: "plaid",
            title: "Textura Plaid",
            subtitle: "TEXTURE · EXCLUSIVA",
            detail: "Textura Plaid. Para usarla debes entrar al juego y descargar todos los paquetes de personajes.",
            imageName: "texture_2",
            targetFileName: ""
        )
    ]
}

enum SkinTextureAsset {
    static func image(named name: String) -> UIImage? {
        if let url = Bundle.main.url(
            forResource: name,
            withExtension: "png",
            subdirectory: "Character/Textures"
        ) ?? Bundle.main.url(forResource: name, withExtension: "png"),
           let image = UIImage(contentsOfFile: url.path) {
            return image
        }
        return nil
    }
}

/// Renderiza una textura real del catálogo, con fallback estable.
struct SkinTextureImageView: View {
    let texture: SkinTexture
    var contentMode: ContentMode = .fill

    var body: some View {
        if let image = SkinTextureAsset.image(named: texture.imageName) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: contentMode)
        } else {
            ZStack {
                LinearGradient(
                    colors: [Tokens.accent.opacity(0.55), Tokens.bgElevated],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "photo")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.55))
            }
        }
    }
}
