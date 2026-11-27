import SwiftUI

/// Pantalla de inicialización de JARVIS. Se muestra después de validar
/// licencia + UDID y da tiempo a que el shell y el preview 3D de AIM terminen
/// de construirse. Es una animación nativa (sin GIFs externos) para no cargar
/// peso ni depender de red.
struct JarvisBootView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var orbit = false
    @State private var breathe = false
    @State private var sweep = false

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)
    private let accentHot = Color(red: 1.0, green: 0.31, blue: 0.38)

    var body: some View {
        ZStack {
            bootBackground
            scanLines
            VStack(spacing: 0) {
                topBrand
                Spacer(minLength: 12)
                logoStage
                Spacer(minLength: 10)
                progressPanel
                bottomRail
            }
            .padding(.horizontal, 26)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Inicializando JARVIS")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 16).repeatForever(autoreverses: false)) { orbit = true }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { breathe = true }
            withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) { sweep = true }
        }
    }

    // MARK: - Fondo

    private var bootBackground: some View {
        ZStack {
            Color(red: 0.012, green: 0.012, blue: 0.018)
            RadialGradient(
                colors: [accent.opacity(0.16), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 430
            )
            .offset(y: -20)
            LinearGradient(
                colors: [.black.opacity(0.15), .clear, .black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var scanLines: some View {
        Canvas { context, size in
            let spacing: CGFloat = 4
            var y: CGFloat = 0
            while y < size.height {
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: 0.5)),
                    with: .color(.white.opacity(0.028))
                )
                y += spacing
            }
        }
        .blendMode(.screen)
        .allowsHitTesting(false)
    }

    // MARK: - Marca

    private var topBrand: some View {
        HStack(spacing: 10) {
            BrandMark(size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text("JARVIS")
                    .font(.system(size: 12, weight: .black))
                    .kerning(2.6)
                    .foregroundStyle(Tokens.textPrimary)
                Text("PRIVATE SYSTEM")
                    .font(.system(size: 7, weight: .heavy))
                    .kerning(1.8)
                    .foregroundStyle(Tokens.textTertiary)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 5, height: 5)
                    .shadow(color: accent, radius: 6)
                Text("SECURE")
                    .font(.system(size: 7.5, weight: .heavy))
                    .kerning(1.4)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
    }

    // MARK: - Logo

    private var logoStage: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [accent.opacity(0.26), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 180
                    )
                )
                .frame(width: 330, height: 330)
                .blur(radius: 14)

            orbitRing(size: 292, trim: 0.66, lineWidth: 1.0, reverse: false)
            orbitRing(size: 238, trim: 0.42, lineWidth: 0.8, reverse: true)
            orbitRing(size: 318, trim: 0.24, lineWidth: 0.6, reverse: false)

            Image("JarvisLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 228, height: 228)
                .blendMode(.screen)
                .scaleEffect(breathe ? 1.025 : 0.985)
                .shadow(color: accent.opacity(0.38), radius: 34, x: 0, y: 12)

            scanSweep
        }
        .frame(maxWidth: .infinity)
        .frame(height: 330)
    }

    private func orbitRing(size: CGFloat, trim: CGFloat, lineWidth: CGFloat, reverse: Bool) -> some View {
        Circle()
            .trim(from: 0, to: trim)
            .stroke(
                AngularGradient(
                    colors: [.clear, accent.opacity(0.10), accentHot.opacity(0.78), .clear],
                    center: .center
                ),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            .frame(width: size, height: size)
            .rotationEffect(.degrees(orbit ? (reverse ? -360 : 360) : 0))
            .opacity(0.9)
    }

    private var scanSweep: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, accentHot.opacity(0.26), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 2)
                .offset(y: sweep ? geo.size.height * 0.82 : 24)
                .blendMode(.screen)
        }
        .frame(width: 250, height: 300)
        .mask(
            RoundedRectangle(cornerRadius: 80, style: .continuous)
                .frame(width: 240, height: 290)
        )
        .allowsHitTesting(false)
    }

    // MARK: - Progreso

    private var progressPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("INICIALIZANDO")
                    .font(.system(size: 8, weight: .heavy))
                    .kerning(2.0)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer()
                Text("\(Int((state.bootProgress * 100).rounded()))%")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundStyle(Tokens.textPrimary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.06))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent, accentHot],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, geo.size.width * state.bootProgress))
                        .shadow(color: accent.opacity(0.65), radius: 8, x: 0, y: 0)
                }
            }
            .frame(height: 5)

            HStack(spacing: 8) {
                Image(systemName: "circle.dotted")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(accentHot)
                Text(state.bootStatus)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                Text("AIM · HOLO · VOICE")
                    .font(.system(size: 7, weight: .heavy))
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Tokens.surface.opacity(0.82))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }

    private var bottomRail: some View {
        HStack {
            Text("JARVIS v\(AppVersion.text)")
                .font(.system(size: 7.5, weight: .heavy))
                .kerning(1.4)
                .foregroundStyle(Tokens.textTertiary)
            Spacer()
            Text("DEVICE VERIFIED · ENGINE READY")
                .font(.system(size: 7.5, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.success.opacity(0.85))
        }
        .padding(.top, 14)
    }
}
