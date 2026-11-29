import SwiftUI

/// Hoja para vincular el UID de Free Fire desde el preview AIM.
///
/// No usa `AppSheet`/`SheetHost` (no toca el enum global de hojas): se presenta
/// con `@State` local en `AimView`. Es una acción voluntaria y no bloqueante.
struct FFLinkSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private func t(_ key: String) -> String {
        L10n.t(key, state.language)
    }

    var body: some View {
        sheetContent
            .presentationDetents([.medium, .large])
            .onChange(of: state.ffIdentity?.uid) { value in
                // Al vincular correctamente la hoja se cierra y el preview
                // recarga el outfit con la nueva identidad.
                if value != nil {
                    dismiss()
                }
            }
            .onChange(of: state.ffIdentity?.isDemo) { value in
                // Re-vinculación de DEMO a cuenta real (mismo UID): se cierra
                // la hoja y el preview recarga el outfit real.
                if value == false {
                    dismiss()
                }
            }
    }

    private var sheetContent: some View {
        SheetShell(
            title: t("Vincular Free Fire"),
            onClose: { dismiss() },
            content: { form }
        )
    }

    @ViewBuilder
    private var form: some View {
        Text(t("Vincular tu UID carga tu outfit equipado en el preview 3D. Se guarda cifrado en este iPhone."))
            .font(Typography.body)
            .foregroundStyle(Tokens.textSecondary)
            .fixedSize(horizontal: false, vertical: true)

        if let identity = state.ffIdentity {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.success)
                Text(t("Cuenta vinculada") + " · " + identity.displayName)
                    .font(Typography.captionStrong)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(identity.maskedUID)
                    .font(Typography.mono)
                    .foregroundStyle(Tokens.textTertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }

        FFLinkForm(compact: true)
    }
}
