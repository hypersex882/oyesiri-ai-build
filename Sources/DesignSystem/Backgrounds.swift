import SwiftUI

/// Fondo global de la app: tormenta roja con nubes a la deriva y rayos.
/// Recreado de forma procedural (sin imágenes ni vídeos de terceros).
struct AppBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Tokens.bg
            StormBackground(reduceMotion: reduceMotion)
        }
        .ignoresSafeArea()
    }
}

/// Nubes + rayos + brasas animadas con `Canvas` y `TimelineView`.
struct StormBackground: View {
    var reduceMotion: Bool = false

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1.0 : 1.0 / 30.0)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                drawGlow(context, size: size)
                drawClouds(context, size: size, time: time)
                drawBolts(context, size: size, time: time)
                drawEmbers(context, size: size, time: time)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Capas

    private func drawGlow(_ context: GraphicsContext, size: CGSize) {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(
                Gradient(colors: [
                    Tokens.accent.opacity(0.22),
                    Tokens.accentDeep.opacity(0.10),
                    Color.clear
                ]),
                center: CGPoint(x: size.width * 0.86, y: -size.height * 0.03),
                startRadius: 6,
                endRadius: size.width * 1.15
            )
        )
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(
                Gradient(colors: [Tokens.accentDeep.opacity(0.16), Color.clear]),
                center: CGPoint(x: size.width * 0.05, y: size.height * 1.06),
                startRadius: 6,
                endRadius: size.width * 0.95
            )
        )
    }

    private func drawClouds(_ context: GraphicsContext, size: CGSize, time: Double) {
        let cloudColor = Color(red: 0.42, green: 0.05, blue: 0.09)
        for index in 0..<7 {
            let phase = Double(index) * 1.73
            let drift = CGFloat(sin(time * 0.045 + phase)) * size.width * 0.07
            let lift = CGFloat(cos(time * 0.03 + phase)) * 16
            let cx = size.width * (0.02 + 0.17 * CGFloat(index)) + drift
            let cy = size.height * (0.06 + 0.055 * CGFloat((index * 3) % 7)) + lift
            let width = size.width * (0.58 + 0.12 * CGFloat(sin(phase)))
            let height = width * 0.30
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: width * 0.14))
                layer.fill(
                    Path(ellipseIn: CGRect(x: cx - width / 2, y: cy - height / 2, width: width, height: height)),
                    with: .color(cloudColor.opacity(0.28))
                )
            }
        }
    }

    private func drawBolts(_ context: GraphicsContext, size: CGSize, time: Double) {
        for index in 0..<3 {
            let phase = Double(index) * 3.17
            let flash = pow(max(0, sin(time * 0.42 + phase)), 12.0)
            guard flash > 0.02 else { continue }
            let x = size.width * (index == 0 ? 0.80 : (index == 1 ? 0.21 : 0.62))
            let bolt = boltPath(
                from: CGPoint(x: x, y: -16),
                length: size.height * (index == 0 ? 0.60 : 0.46),
                seed: time * 0.25 + phase
            )
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Tokens.accentHi.opacity(0.95), radius: 16))
                layer.stroke(bolt, with: .color(Color.white.opacity(flash)), lineWidth: 2.0)
                layer.stroke(bolt, with: .color(Tokens.accent.opacity(flash * 0.85)), lineWidth: 5.5)
            }
        }
    }

    private func drawEmbers(_ context: GraphicsContext, size: CGSize, time: Double) {
        for index in 0..<16 {
            let seed = Double(index)
            let speed = 0.035 + 0.015 * (seed.truncatingRemainder(dividingBy: 3))
            let progress = (time * speed + seed * 0.137).truncatingRemainder(dividingBy: 1)
            let x = size.width * CGFloat(0.06 + 0.88 * ((seed * 0.618).truncatingRemainder(dividingBy: 1)))
            let y = size.height * CGFloat(1.05 - progress * 0.9)
            let radius = CGFloat(1.0 + 1.6 * ((seed * 0.37).truncatingRemainder(dividingBy: 1)))
            context.fill(
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                with: .color(Tokens.accentHi.opacity(0.28 + 0.35 * (1 - progress)))
            )
        }
    }

    private func boltPath(from start: CGPoint, length: CGFloat, seed: Double) -> Path {
        var path = Path()
        path.move(to: start)
        var x = start.x
        var y = start.y
        let segments = 10
        let step = length / CGFloat(segments)
        for segment in 1...segments {
            let jitter = CGFloat(sin(seed + Double(segment) * 2.37)) * 22
            x += jitter * CGFloat(segment % 2 == 0 ? 0.8 : -0.8)
            y += step
            path.addLine(to: CGPoint(x: x, y: y))
        }
        return path
    }
}

/// Fondo de las hojas (sheet): color elevado a pantalla completa.
struct SheetBackground: View {
    var body: some View {
        Tokens.bgElevated
            .ignoresSafeArea()
    }
}
