import SwiftUI

/// Tarjeta hero con borde degradado rojo y halo suave.
struct HeroCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(
                Tokens.bgElevated,
                in: RoundedRectangle(cornerRadius: Tokens.cardRadius + 1, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.cardRadius + 1, style: .continuous)
                    .strokeBorder(Tokens.heroBorderGradient, lineWidth: 1.2)
            )
            .shadow(color: Tokens.accent.opacity(0.18), radius: 24, x: 0, y: 12)
    }
}
