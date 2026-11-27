import SwiftUI

/// Tarjeta de métrica (2 columnas): icono + título, valor y pista.
struct MetricTile: View {
    let systemImage: String
    let title: String
    let value: String
    let hint: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Tokens.textTertiary)
                Text(title)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
            }
            Text(value)
                .font(Typography.body).fontWeight(.semibold)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(hint)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .glassCardBackground(cornerRadius: 15)
        .accessibilityElement(children: .combine)
    }
}
