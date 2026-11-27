import SwiftUI

/// Fila con interruptor. El switch usa el acento rojo de la app.
struct ToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }
        }
        .tint(Tokens.accent)
        .frame(minHeight: 48)
    }
}
