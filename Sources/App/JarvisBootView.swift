import Foundation
import SwiftUI

/// Pantalla de inicialización de JARVIS. Usa una marca propia (núcleo J con
/// capas de cristal), sin la imagen de referencia, y muestra telemetría real
/// de la sesión mientras el shell y el preview 3D de AIM se construyen.
struct JarvisBootView: View {
    @EnvironmentObject private var state: AppState

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)
    private let accentHot = Color(red: 1.0, green: 0.34, blue: 0.40)
    private let panel = Color(red: 0.065, green: 0.07, blue: 0.09)

    var body: some View {
        ZStack {
            bootBackground
            gridOverlay
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 4)
                coreStage
                Spacer(minLength: 2)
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
    }

    // MARK: - Fondo

    private var bootBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.075, green: 0.085, blue: 0.115),
                    Color(red: 0.035, green: 0.038, blue: 0.055),
                    Color(red: 0.085, green: 0.038, blue: 0.052)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [accent.opacity(0.20), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 420
            )
            .offset(y: -30)
            RadialGradient(
                colors: [Color(red: 0.18, green: 0.24, blue: 0.38).opacity(0.25), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 330
            )
            LinearGradient(
                colors: [Color.white.opacity(0.025), .clear, Color(red: 0.03, green: 0.035, blue: 0.05).opacity(0.30)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var gridOverlay: some View {
        Canvas { context, size in
            var x: CGFloat = -size.height
            while x < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                context.stroke(path, with: .color(.white.opacity(0.026)), lineWidth: 0.5)
                x += 42
            }
            var y: CGFloat = 0
            while y < size.height {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.018)), lineWidth: 0.5)
                y += 42
            }
        }
        .mask(
            LinearGradient(
                colors: [.clear, .white.opacity(0.9), .white.opacity(0.45), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .allowsHitTesting(false)
    }

    // MARK: - Cabecera

    private var topBar: some View {
        HStack(spacing: 10) {
            JarvisMark(size: 29, live: false)
            VStack(alignment: .leading, spacing: 1) {
                Text("JARVIS")
                    .font(.system(size: 12, weight: .black))
                    .kerning(2.8)
                    .foregroundStyle(Tokens.textPrimary)
                Text("PRIVATE INTELLIGENCE")
                    .font(.system(size: 6.5, weight: .heavy))
                    .kerning(1.6)
                    .foregroundStyle(Tokens.textTertiary)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 5, height: 5)
                    .shadow(color: accent, radius: 6)
                Text("SECURE CORE")
                    .font(.system(size: 7, weight: .heavy))
                    .kerning(1.3)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
    }

    // MARK: - Núcleo

    private var coreStage: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [accent.opacity(0.24), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 175
                    )
                )
                .frame(width: 310, height: 310)
                .blur(radius: 18)

            JarvisMark(size: 238, live: true, progress: state.bootProgress)
                .offset(y: 2)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 258)
    }

    // MARK: - Telemetría real

    private var systemInfo: some View {
        VStack(spacing: 7) {
            HStack(spacing: 7) {
                infoCell("LICENCIA", value: "\(state.bootLicensePlan) · \(state.bootLicenseMasked)")
                infoCell("UDID", value: state.bootUDIDMasked)
            }
            HStack(spacing: 7) {
                infoCell("DISPOSITIVO", value: state.bootDeviceLine)
                infoCell("VENCE", value: state.bootLicenseExpiry)
            }
            HStack(spacing: 7) {
                infoCell("SERVIDOR", value: state.bootServerLine)
                infoCell("MOTOR", value: state.bootEngineLine)
            }
            HStack(spacing: 7) {
                infoCell("SELECCIÓN", value: state.bootSelectionLine)
                infoCell("PAQUETES", value: state.bootPackagesLine)
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(panel.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 4) {
                Circle()
                    .fill(Tokens.success)
                    .frame(width: 4, height: 4)
                Text("LIVE")
                    .font(.system(size: 5.8, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(Tokens.success.opacity(0.9))
            }
            .padding(7)
        }
    }

    private func infoCell(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 6.3, weight: .heavy))
                .kerning(1.15)
                .foregroundStyle(Tokens.textTertiary)
            Text(value)
                .font(.system(size: 8.0, weight: .semibold, design: .monospaced))
                .foregroundStyle(Tokens.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.60)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.032))
        )
    }

    // MARK: - Progreso

    private var progressPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text("INICIALIZANDO NÚCLEO")
                    .font(.system(size: 7.2, weight: .heavy))
                    .kerning(1.8)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer()
                Text("\(Int((state.bootProgress * 100).rounded()))%")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(Tokens.textPrimary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.065))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent, accentHot, Color(red: 1, green: 0.55, blue: 0.55)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, geo.size.width * state.bootProgress))
                        .shadow(color: accent.opacity(0.7), radius: 7, x: 0, y: 0)
                }
            }
            .frame(height: 4.5)

            HStack(spacing: 7) {
                Circle()
                    .fill(accentHot)
                    .frame(width: 5, height: 5)
                    .shadow(color: accentHot, radius: 5)
                Text(state.bootStatus)
                    .font(.system(size: 9.3, weight: .semibold))
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
                Spacer(minLength: 0)
                Text("VOICE · SIRI · AIM 3D")
                    .font(.system(size: 6.3, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(panel.opacity(0.58))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.white.opacity(0.075), lineWidth: 1)
        )
        .padding(.top, 10)
    }

    // MARK: - Pie

    private var bottomRail: some View {
        VStack(spacing: 0) {
            HStack {
                Text(state.bootAppLine)
                    .font(.system(size: 6.9, weight: .heavy))
                    .kerning(0.9)
                    .foregroundStyle(Tokens.textTertiary)
                Spacer()
                Text("DEVICE VERIFIED · CORE READY")
                    .font(.system(size: 6.9, weight: .heavy))
                    .kerning(1.0)
                    .foregroundStyle(Tokens.success.opacity(0.85))
            }
            Text("FUERA DE LA APP · «Oye Siri, activar parches en JARVIS»")
                .font(.system(size: 7.0, weight: .medium))
                .kerning(0.3)
                .foregroundStyle(Tokens.textTertiary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 6)
        }
        .padding(.top, 11)
    }
}

// MARK: - Marca propia de JARVIS

/// Marca original del núcleo JARVIS: un monograma J sobre capas de cristal,
/// con anillos orbitales y anillo de progreso. No usa la imagen de referencia.
private struct JarvisMark: View {
    var size: CGFloat
    var live: Bool
    var progress: Double = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var orbit = false
    @State private var breathe = false

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)
    private let accentHot = Color(red: 1.0, green: 0.34, blue: 0.40)

    var body: some View {
        ZStack {
            if live {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [accentHot.opacity(0.24), accent.opacity(0.08), .clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: size * 0.64
                        )
                    )
                    .blur(radius: size * 0.06)
            }

            // Anillo de progreso
            Circle()
                .stroke(Color.white.opacity(0.035), lineWidth: max(0.8, size * 0.006))
                .frame(width: size * 0.92, height: size * 0.92)
            if live {
                Circle()
                    .trim(from: 0, to: max(0.018, min(progress, 1.0)))
                    .stroke(
                        AngularGradient(
                            colors: [accentHot, accent, .clear],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: max(1.4, size * 0.012), lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: size * 0.92, height: size * 0.92)
                    .shadow(color: accent.opacity(0.8), radius: size * 0.035)
            }

            // Órbitas
            Circle()
                .trim(from: 0.08, to: 0.66)
                .stroke(
                    AngularGradient(
                        colors: [.clear, accent.opacity(0.15), accentHot.opacity(0.8), .clear],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: max(0.7, size * 0.006), lineCap: .round)
                )
                .frame(width: size * 0.78, height: size * 0.78)
                .rotationEffect(.degrees(orbit ? 360 : 0))
            Circle()
                .trim(from: 0.22, to: 0.52)
                .stroke(
                    AngularGradient(
                        colors: [.clear, Color.white.opacity(0.35), accentHot.opacity(0.55), .clear],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: max(0.5, size * 0.004), lineCap: .round)
                )
                .frame(width: size * 0.67, height: size * 0.67)
                .rotationEffect(.degrees(orbit ? -360 : 0))

            // Capas de cristal (marca propia, no la imagen)
            ForEach(0..<3, id: \.self) { index in
                RoundedRectangle(cornerRadius: size * 0.11, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.26 - Double(index) * 0.05),
                                accent.opacity(0.32 - Double(index) * 0.06),
                                Color.white.opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: max(0.7, size * 0.006)
                    )
                    .frame(
                        width: size * (0.56 - CGFloat(index) * 0.085),
                        height: size * (0.56 - CGFloat(index) * 0.085)
                    )
                    .rotationEffect(.degrees(45))
                    .offset(y: -CGFloat(index) * size * 0.055)
                    .opacity(0.95 - Double(index) * 0.18)
            }

            // Cristal central
            RoundedRectangle(cornerRadius: size * 0.085, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.13),
                            Color(red: 0.10, green: 0.10, blue: 0.14),
                            Color(red: 0.015, green: 0.015, blue: 0.025)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size * 0.37, height: size * 0.37)
                .rotationEffect(.degrees(45))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.085, style: .continuous)
                        .strokeBorder(accent.opacity(0.36), lineWidth: max(0.6, size * 0.005))
                        .rotationEffect(.degrees(45))
                )
                .shadow(color: accent.opacity(0.35), radius: size * 0.06)

            // Monograma J
            JarvisJShape()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white,
                            Color(red: 1.0, green: 0.55, blue: 0.58),
                            accentHot,
                            Color.white.opacity(0.75)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(
                        lineWidth: max(1.2, size * 0.022),
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .frame(width: size * 0.19, height: size * 0.26)
                .shadow(color: accentHot.opacity(0.8), radius: size * 0.035)
                .scaleEffect(breathe ? 1.025 : 0.985)

            // Chispas orbitales
            ForEach(0..<4, id: \.self) { index in
                Circle()
                    .fill(index % 2 == 0 ? accentHot : Color.white.opacity(0.6))
                    .frame(width: max(1.2, size * 0.009), height: max(1.2, size * 0.009))
                    .offset(
                        x: CGFloat(cos(Double(index) * .pi / 2 + (orbit ? .pi : 0)) * Double(size) * 0.39),
                        y: CGFloat(sin(Double(index) * .pi / 2 + (orbit ? .pi : 0)) * Double(size) * 0.39)
                    )
                    .opacity(0.7)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { orbit = true }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

/// Monograma J dibujado con curvas: una J tecnológica, no una fuente genérica.
private struct JarvisJShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.62, y: h * 0.06))
        p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.62))
        p.addCurve(
            to: CGPoint(x: w * 0.16, y: h * 0.67),
            control1: CGPoint(x: w * 0.62, y: h * 0.92),
            control2: CGPoint(x: w * 0.22, y: h * 0.98)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.30),
            control1: CGPoint(x: w * 0.06, y: h * 0.53),
            control2: CGPoint(x: w * 0.06, y: h * 0.43)
        )
        return p
    }
}
