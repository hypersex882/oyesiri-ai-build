import SwiftUI

/// Estado vacío estándar con icono, título, mensaje y acción opcional.
struct EmptyState: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(Tokens.textTertiary)
            Text(title)
                .font(Typography.body).fontWeight(.semibold)
                .foregroundStyle(Tokens.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.accentHi)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Tokens.accentSoft, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(minHeight: Tokens.minTouch)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 16)
    }
}
