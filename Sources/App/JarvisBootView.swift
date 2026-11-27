import SwiftUI

/// Pantalla de inicialización de JARVIS. Muestra información real de la
/// sesión (licencia, UDID, dispositivo, servidor, motor y selección) mientras
/// el shell y el preview 3D de AIM terminan de construirse.
struct JarvisBootView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var orbit = false
    @State private var breathe = false
    @State private var sweep = false

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)
    private let accentHot = Color(red: 1.0, green: 0.31, blue: 0.38)
    private let graphite = Color(red: 0.065, green: 0.07, blue: 0.095)

    var body: some View {
        ZStack {
            bootBackground
            scanLines
            VStack(spacing: 0) {
                topBrand
                Spacer(minLength: 6)
                logoStage
                Spacer(minLength: 4)
                systemInfo
                progressPanel
                bottomRail
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 20)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Inicializando JARVIS")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) { orbit = true }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breathe = true }
            withAnimation(.linear(duration: 3.1).repeatForever(autoreverses: false)) { sweep = true }
        }
    }

    // MARK: - Fondo (sin bloques negros)

    private var bootBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.085, green: 0.095, blue: 0.125),
                    Color(red: 0.045, green: 0.047, blue: 0.065),
                    Color(red: 0.095, green: 0.045, blue: 0.060)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [accent.opacity(0.20), .clear],
                center: .center,
                startRadius: 30,
                endRadius: 430
            )
            .offset(y: -20)
            RadialGradient(
                colors: [Color(red: 0.18, green: 0.22, blue: 0.34).opacity(0.28), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 330
            )
            LinearGradient(
                colors: [
                    Color.white.opacity(0.045),
                    .clear,
                    Color(red: 0.035, green: 0.04, blue: 0.06).opacity(0.35)
                ],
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
                    with: .color(.white.opacity(0.032))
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
                Text("SECURE SESSION")
                    .font(.system(size: 7.5, weight: .heavy))
                    .kerning(1.2)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
    }

    // MARK: - Logo transparente

    private var logoStage: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [accent.opacity(0.22), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 170
                    )
                )
                .frame(width: 300, height: 300)
                .blur(radius: 16)

            orbitRing(size: 258, trim: 0.66, lineWidth: 1.0, reverse: false)
            orbitRing(size: 214, trim: 0.40, lineWidth: 0.8, reverse: true)
            orbitRing(size: 282, trim: 0.22, lineWidth: 0.6, reverse: false)

            Image("JarvisLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 205, height: 205)
                .scaleEffect(breathe ? 1.025 : 0.985)
                .shadow(color: accent.opacity(0.40), radius: 30, x: 0, y: 10)

            scanSweep
        }
        .frame(maxWidth: .infinity)
        .frame(height: 248)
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
                        colors: [.clear, accentHot.opacity(0.24), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 2)
                .offset(y: sweep ? geo.size.height * 0.82 : 20)
                .blendMode(.screen)
        }
        .frame(width: 230, height: 280)
        .mask(
            RoundedRectangle(cornerRadius: 74, style: .continuous)
                .frame(width: 225, height: 270)
        )
        .allowsHitTesting(false)
    }

    // MARK: - Información real de la sesión

    private var systemInfo: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                infoCell("LICENCIA", value: "\(state.bootLicensePlan) · \(state.bootLicenseMasked)")
                infoCell("UDID", value: state.bootUDIDMasked)
            }
            HStack(spacing: 8) {
                infoCell("DISPOSITIVO", value: state.bootDeviceLine)
                infoCell("SERVIDOR", value: state.bootServerLine)
            }
            HStack(spacing: 8) {
                infoCell("MOTOR", value: state.bootEngineLine)
                infoCell("SELECCIÓN", value: state.bootSelectionLine)
            }
            HStack(spacing: 8) {
                infoCell("VOZ", value: state.bootVoiceLine)
                infoCell("PAQUETES", value: state.bootPackagesLine)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(graphite.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.09), lineWidth: 1)
        )
    }

    private func infoCell(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 6.5, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Text(value)
                .font(.system(size: 8.2, weight: .semibold, design: .monospaced))
                .foregroundStyle(Tokens.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.035))
        )
    }

    // MARK: - Progreso

    private var progressPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text("INICIALIZANDO")
                    .font(.system(size: 7.5, weight: .heavy))
                    .kerning(2.0)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer()
                Text("\(Int((state.bootProgress * 100).rounded()))%")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(Tokens.textPrimary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.07))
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
            .frame(height: 4.5)

            HStack(spacing: 7) {
                Image(systemName: "circle.dotted")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(accentHot)
                Text(state.bootStatus)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Spacer(minLength: 0)
                Text("AIM 3D · VOICE · SIRI")
                    .font(.system(size: 6.5, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(graphite.opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .padding(.top, 12)
    }

    private var bottomRail: some View {
        VStack(spacing: 0) {
            HStack {
                Text("JARVIS \(state.bootVersionLine)")
                    .font(.system(size: 7.2, weight: .heavy))
                    .kerning(1.3)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer()
                Text("DEVICE VERIFIED · ENGINE READY")
                    .font(.system(size: 7.2, weight: .heavy))
                    .kerning(1.1)
                    .foregroundStyle(Tokens.success.opacity(0.85))
            }
            Text("FUERA DE LA APP · «Oye Siri, activar parches en JARVIS»")
                .font(.system(size: 7.2, weight: .medium))
                .kerning(0.4)
                .foregroundStyle(Tokens.textTertiary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 7)
        }
        .padding(.top, 12)
    }
}
