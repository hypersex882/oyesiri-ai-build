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
    /// Las capturas de la IPA son grandes (hasta ~2 MB / 4K). Renderizarlas
    /// varias veces (fondo difuminado + frente + miniatura) decodifica la misma
    /// imagen varias veces en el hilo principal y puede congelar/descontrolar la
    /// interfaz. Se cachea una versión reducida y se reutiliza.
    private static let cache = NSCache<NSString, UIImage>()

    static func image(named name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }
        guard let url = Bundle.main.url(
            forResource: name,
            withExtension: "png",
            subdirectory: "Character/Textures"
        ) ?? Bundle.main.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        let reduced = downscaled(image, maxDimension: 1200)
        cache.setObject(reduced, forKey: name as NSString)
        return reduced
    }

    private static func downscaled(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let largest = max(size.width, size.height)
        guard largest > maxDimension, largest > 0 else { return image }
        let scale = maxDimension / largest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

/// Renderiza una textura real del catálogo, con fallback estable.
/// Siempre resizable y recortada: nunca aporta un tamaño intrínseco enorme que
/// pueda desbordar el layout del estudio.
struct SkinTextureImageView: View {
    let texture: SkinTexture
    var contentMode: ContentMode = .fill

    var body: some View {
        Group {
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
        .clipped()
    }
}
