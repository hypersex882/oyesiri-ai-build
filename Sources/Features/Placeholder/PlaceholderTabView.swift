import SwiftUI

/// Pestaña en preparación: se rellena cuando el usuario indique su contenido.
struct PlaceholderTabView: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        ZStack {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Tokens.accentSoft)
                        .frame(width: 92, height: 92)
                    Circle()
                        .strokeBorder(Tokens.accent.opacity(0.35), lineWidth: 1)
                        .frame(width: 92, height: 92)
                    Image(systemName: systemImage)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Tokens.accentHi)
                }
                Text(title)
                    .font(Typography.screenTitle)
                    .foregroundStyle(Tokens.textPrimary)
                Text(subtitle)
                    .font(Typography.body)
                    .foregroundStyle(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 320)
                Text("PRÓXIMAMENTE")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(2.2)
                    .foregroundStyle(Tokens.textTertiary)
                    .padding(.top, 6)
            }
            .padding(.horizontal, Tokens.screenPadding)
        }
    }
}
