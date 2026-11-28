import SwiftUI

/// Fondo global de la app. El vídeo de rayos/nubes es opcional (Ajustes) y se
/// sustituye por un fondo estático de bajo coste cuando está desactivado o el
/// usuario tiene «Reducir movimiento».
struct AppBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("jarvis.videoBackgroundEnabled") private var videoBackgroundEnabled = true

    private var useVideo: Bool {
        videoBackgroundEnabled && !reduceMotion && LoopingVideoBackground.isAvailable
    }

    var body: some View {
        ZStack {
            Tokens.bg

            if useVideo {
                LoopingVideoBackground()
                    .ignoresSafeArea()
            } else {
                StaticPremiumBackdrop()
            }

            Tokens.bg.opacity(useVideo ? 0.50 : 0.24)
                .ignoresSafeArea()

            LinearGradient(
                colors: [
                    Color.black.opacity(useVideo ? 0.38 : 0.28),
                    Color.black.opacity(useVideo ? 0.10 : 0.04),
                    Color.black.opacity(useVideo ? 0.62 : 0.50)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [Tokens.accent.opacity(useVideo ? 0.24 : 0.14), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 440
            )
            .ignoresSafeArea()

            EmberParticlesOverlay(count: reduceMotion ? 0 : (useVideo ? 26 : 14))
        }
        .ignoresSafeArea()
    }
}

/// Fondo estático premium para el modo sin vídeo: degradado + rejilla sutil.
private struct StaticPremiumBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.045, green: 0.040, blue: 0.060),
                    Tokens.bg,
                    Color(red: 0.075, green: 0.038, blue: 0.050)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                let step: CGFloat = 46
                var x: CGFloat = 0
                while x < size.width {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(path, with: .color(.white.opacity(0.022)), lineWidth: 0.5)
                    x += step
                }
                var y: CGFloat = 0
                while y < size.height {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(path, with: .color(.white.opacity(0.016)), lineWidth: 0.5)
                    y += step
                }
            }
            .mask(
                LinearGradient(
                    colors: [.clear, .white.opacity(0.75), .white.opacity(0.35), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            RadialGradient(
                colors: [Tokens.accent.opacity(0.10), .clear],
                center: .top,
                startRadius: 8,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Fondo de las hojas (sheet): color elevado a pantalla completa.
struct SheetBackground: View {
    var body: some View {
        Tokens.bgElevated
            .ignoresSafeArea()
    }
}
