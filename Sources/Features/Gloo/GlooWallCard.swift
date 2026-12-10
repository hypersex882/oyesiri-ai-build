import SwiftUI

/// Tarjeta privada (solo dueño) para preparar/activar el wallhack GLOO:
/// muro Gloo transparente empaquetado en la app (no pasa por el servidor).
struct GlooWallCard: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AimEnterprise.greenHi)
                Text("GLOO · PARED TRANSPARENTE")
                    .font(.system(size: 11, weight: .heavy))
                    .kerning(1.1)
                    .foregroundStyle(Tokens.textPrimary)
                Spacer(minLength: 0)
                Text("FF NORMAL")
                    .font(.system(size: 8, weight: .bold))
                    .kerning(0.8)
                    .foregroundStyle(Tokens.textTertiary)
            }

            Text(state.glooStatus)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            PrimaryButton("PREPARAR GLOO", systemImage: "wand.and.stars") {
                state.prepareGlooWall()
            }

            HStack(spacing: 8) {
                SecondaryButton("ACTIVAR GLOO", systemImage: "bolt.fill") {
                    state.activateGlooWall()
                }
                SecondaryButton("DESACTIVAR", systemImage: "arrow.uturn.backward") {
                    state.deactivateGlooWall()
                }
            }

            Text("Solo para el dueño · no publicar · experimental")
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(Tokens.textTertiary)
        }
        .padding(12)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .strokeBorder(AimEnterprise.green.opacity(0.35), lineWidth: 1)
        )
    }
}
