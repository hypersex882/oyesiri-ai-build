import SwiftUI

/// Campo de búsqueda con icono de lupa.
struct SearchField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Tokens.textTertiary)
            TextField(placeholder, text: $text)
                .font(Typography.body)
                .foregroundStyle(Tokens.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.textTertiary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Borrar búsqueda")
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 46)
        .background(Tokens.input, in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                .strokeBorder(Tokens.stroke, lineWidth: 1)
        )
    }
}
