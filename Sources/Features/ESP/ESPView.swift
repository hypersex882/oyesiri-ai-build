import SwiftUI

/// Pestaña «ESP» (0.10.23).
///
/// De momento es una pantalla de presentación: el módulo ESP real se conectará
/// aquí sin volver a tocar la barra de pestañas.
struct ESPView: View {
    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(
                    eyebrow: "MÓDULO",
                    title: "ESP",
                    subtitle: "Espacio reservado para el nuevo módulo ESP."
                )
                card
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "eye.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Tokens.accent)
            Text("PRÓXIMAMENTE")
                .font(.system(size: 10, weight: .heavy))
                .kerning(1.4)
                .foregroundStyle(Tokens.accent)
            Text("Estamos preparando el módulo ESP. En la próxima actualización estará disponible desde esta pestaña.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }
}
