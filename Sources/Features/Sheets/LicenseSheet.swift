import SwiftUI

/// Hoja de licencia: estado de la sesión y acciones.
struct LicenseSheet: View {
    @EnvironmentObject private var state: AppState

    private var expiryText: String {
        if state.isDemoSession { return "Demo" }
        guard let date = state.remoteSession?.license?.expiresDate else { return "—" }
        return Formatting.timestamp(date)
    }

    private var maskedKey: String {
        let stored = state.remoteSession?.license?.keyMasked ?? ""
        return RemoteConfig.sanitizedLicenseMask(stored)
    }

    var body: some View {
        SheetShell(title: "Licencia", onClose: { state.dismissSheet() }) {
            GlassCard {
                VStack(spacing: 0) {
                    row(title: "Clave", value: maskedKey, mono: true)
                    divider
                    HStack(spacing: 8) {
                        Text("Estado")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                        Spacer(minLength: 6)
                        StatusPill(text: state.isDemoSession ? "Demo" : "Activa", kind: .ok)
                    }
                    .frame(minHeight: 40)
                    divider
                    row(title: "Caduca", value: expiryText, mono: false)
                    divider
                    row(title: "Modo", value: state.isDemoSession ? "Demostración" : "Licencia", mono: false)
                }
            }

            SecondaryButton("Gestionar licencia", systemImage: "key.fill") {
                state.present(.buy)
            }

            Button {
                state.requestSignOut()
            } label: {
                Text("Cerrar sesión")
                    .font(Typography.button)
                    .foregroundStyle(Tokens.danger)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Tokens.danger.opacity(0.10), in: RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.controlRadius, style: .continuous)
                            .strokeBorder(Tokens.danger.opacity(0.28), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minHeight: Tokens.minTouch)

            if state.isDemoSession {
                Text("La clave de esta demo no se valida contra ningún servidor.")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(title: String, value: String, mono: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
            Spacer(minLength: 6)
            Text(value)
                .font(mono ? Typography.mono : Typography.caption)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
        }
        .frame(minHeight: 40)
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
    }
}
