import Foundation
import SwiftUI

/// Pantalla de inicialización de JARVIS.
///
/// Diseño limpio: marca original de JARVIS (núcleo J + capas de cristal +
/// órbitas) y anillo de progreso. Sin telemetría, sin textos de estado y sin
/// el pie de versión. Da tiempo a que el shell y el preview 3D de AIM se
/// construyan antes de mostrar la interfaz.
struct JarvisBootView: View {
    @EnvironmentObject private var state: AppState

    private let accent = Color(red: 0.93, green: 0.12, blue: 0.22)
    private let accentHot = Color(red: 1.0, green: 0.34, blue: 0.40)

    var body: some View {
        ZStack {
            bootBackground
            gridOverlay
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                coreStage
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 26)
            .padding(.top, 22)
            .padding(.bottom, 22)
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
                endRadius: 430
            )
            .offset(y: -20)
            RadialGradient(
                colors: [Color(red: 0.18, green: 0.24, blue: 0.38).opacity(0.24), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 330
            )
            LinearGradient(
                colors: [
                    Color.white.opacity(0.025),
                    .clear,
                    Color(red: 0.03, green: 0.035, blue: 0.05).opacity(0.28)
                ],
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
                context.stroke(path, with: .color(.white.opacity(0.024)), lineWidth: 0.5)
                x += 42
            }
            var y: CGFloat = 0
            while y < size.height {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.016)), lineWidth: 0.5)
                y += 42
            }
        }
        .mask(
            LinearGradient(
                colors: [.clear, .white.opacity(0.85), .white.opacity(0.40), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .allowsHitTesting(false)
    }

    // MARK: - Cabecera discreta

    private var topBar: some View {
        HStack(spacing: 10) {
            JarvisMark(size: 28, live: false)
            Text("JARVIS")
                .font(.system(size: 11, weight: .black))
                .kerning(2.8)
                .foregroundStyle(Tokens.textPrimary)
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 4.5, height: 4.5)
                    .shadow(color: accent, radius: 5)
                Text("PRIVATE CORE")
                    .font(.system(size: 6.5, weight: .heavy))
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
                        colors: [accent.opacity(0.22), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 200
                    )
                )
                .frame(width: 360, height: 360)
                .blur(radius: 20)

            JarvisMark(size: 285, live: true, progress: state.bootProgress)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Marca propia de JARVIS

/// Marca original del núcleo JARVIS: monograma J sobre capas de cristal, con
/// anillos orbitales y anillo de progreso. No usa ninguna imagen externa.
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

            Circle()
                .stroke(Color.white.opacity(0.035), lineWidth: max(0.8, size * 0.006))
                .frame(width: size * 0.92, height: size * 0.92)

            if live {
                Circle()
                    .trim(from: 0, to: max(0.018, min(progress, 1.0)))
                    .stroke(
                        AngularGradient(colors: [accentHot, accent, .clear], center: .center),
                        style: StrokeStyle(lineWidth: max(1.4, size * 0.012), lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: size * 0.92, height: size * 0.92)
                    .shadow(color: accent.opacity(0.8), radius: size * 0.035)
            }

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
