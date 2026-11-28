import SwiftUI

/// Pestaña en preparación: solo icono, título y «PRÓXIMAMENTE».
struct ComingSoonView: View {
    @EnvironmentObject private var state: AppState
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                eyebrow: "EN PREPARACIÓN",
                title: title,
                subtitle: "Este módulo estará disponible pronto."
            ) {
                EmptyView()
            }
            .padding(.top, 8)

            Spacer(minLength: 24)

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
                Text(L10n.t("PRÓXIMAMENTE", state.language))
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(2.4)
                    .foregroundStyle(Tokens.textTertiary)
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 60)
        }
        .padding(.horizontal, Tokens.screenPadding)
    }
}
