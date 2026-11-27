import SwiftUI

/// Fondo global de la app: vídeo real de rayos/nubes + oscurecido + partículas.
struct AppBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Tokens.bg
            LoopingVideoBackground()
                .ignoresSafeArea()
            Tokens.bg.opacity(0.50)
                .ignoresSafeArea()
            LinearGradient(
                colors: [
                    Color.black.opacity(0.38),
                    Color.black.opacity(0.10),
                    Color.black.opacity(0.62)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [Tokens.accent.opacity(0.24), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 440
            )
            .ignoresSafeArea()
            EmberParticlesOverlay(count: reduceMotion ? 0 : 26)
        }
        .ignoresSafeArea()
    }
}

/// Fondo de las hojas (sheet): color elevado a pantalla completa.
struct SheetBackground: View {
    var body: some View {
        Tokens.bgElevated
            .ignoresSafeArea()
    }
}
