import SwiftUI

/// Pestaña Skins de la build pública.
///
/// La build pública NO incluye el catálogo de skins (IDs/nombres reales del
/// juego) ni los modelos/texturas del personaje: ese contenido vive en el
/// servidor. Aquí solo se muestra un placeholder de marca.
struct SkinsView: View {
    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 14) {
                BrandMark(size: 64)
                Text("SKINS")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(Tokens.textPrimary)
                Text("PRÓXIMAMENTE")
                    .font(.system(size: 12, weight: .heavy))
                    .kerning(2.2)
                    .foregroundStyle(Tokens.accentHi)
                Text("El catálogo de skins estará disponible próximamente.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 34)
            }
            .padding(.bottom, 40)
        }
    }
}
