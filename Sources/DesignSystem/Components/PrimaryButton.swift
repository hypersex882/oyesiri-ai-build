import SwiftUI

/// Botón principal: degradado rojo, texto blanco y sombra de acento.
struct PrimaryButton: View {
    private let title: String
    private let systemImage: String?
    private let action: () -> Void

    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(title)
                    .font(Typography.button)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .foregroundStyle(Color.white)
            .background(
                Tokens.buttonGradient,
                in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: Tokens.accent.opacity(0.32), radius: 14, x: 0, y: 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: Tokens.minTouch)
    }
}
