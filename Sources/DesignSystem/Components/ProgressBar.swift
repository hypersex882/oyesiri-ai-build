import SwiftUI

/// Barra de progreso fina con degradado de acento.
struct ProgressBar: View {
    let value: Double
    var tint: Color = Tokens.accent

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Tokens.input)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [tint, Tokens.accentHi],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: CGFloat(max(0.0, min(1.0, value))) * geometry.size.width)
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel("Progreso")
        .accessibilityValue(Text(Formatting.percent(value)))
    }
}
