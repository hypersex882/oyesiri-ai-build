import SwiftUI

/// Fila de lista: icono, título, subtítulo, detalle y chevron.
/// Si se pasa `action` se comporta como botón; si no, es solo lectura.
struct ListRow: View {
    let systemImage: String
    let title: String
    var subtitle: String? = nil
    var detail: String? = nil
    var showsChevron: Bool = true
    var tint: Color = Tokens.accentHi
    var action: (() -> Void)? = nil

    var body: some View {
        if let action = action {
            Button(action: action) {
                row
            }
            .buttonStyle(.plain)
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 11) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            if let detail = detail {
                Text(detail)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }
}
