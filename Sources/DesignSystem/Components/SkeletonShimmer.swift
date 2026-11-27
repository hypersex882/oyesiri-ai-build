import SwiftUI

/// Placeholder de carga con pulso suave. Respeta «reducir movimiento».
struct SkeletonShimmer: View {
    var height: CGFloat = 12
    var cornerRadius: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Tokens.surfaceStrong)
            .frame(height: height)
            .opacity(pulsing ? 0.9 : 0.45)
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: pulsing)
            .onAppear { pulsing = true }
            .accessibilityLabel("Cargando")
    }
}
