import SwiftUI

/// Micro-etiqueta de sección: MAYÚSCULAS, tracking amplio y barra roja de 3 px.
struct SectionLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Tokens.accent)
                .frame(width: 3, height: 11)
            Text(text.uppercased())
                .font(Typography.micro)
                .kerning(1.4)
                .foregroundStyle(Tokens.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
}
