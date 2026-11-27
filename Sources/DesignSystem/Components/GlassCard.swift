import SwiftUI

extension View {
    /// Superficie glass (5,5 % de blanco) con borde de 1 px.
    func glassCardBackground(cornerRadius: CGFloat = Tokens.cardRadius) -> some View {
        self
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Tokens.stroke, lineWidth: 1)
            )
    }
}

/// Tarjeta base del sistema: superficie glass, radio 18 y borde de 1 px.
struct GlassCard<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .glassCardBackground()
    }
}
