import SwiftUI

/// Hoja Gestalt: ajustes de ejemplo con interruptores.
struct GestaltSheet: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: "Ajustes Gestalt", onClose: { state.dismissSheet() }) {
            GlassCard {
                VStack(spacing: 0) {
                    ForEach(Array(state.gestaltSettings.indices), id: \.self) { index in
                        let setting = state.gestaltSettings[index]
                        ToggleRow(
                            title: setting.title,
                            subtitle: setting.subtitle,
                            isOn: Binding(
                                get: { setting.isOn },
                                set: { _ in state.toggleGestalt(setting) }
                            )
                        )
                        if index < state.gestaltSettings.count - 1 {
                            divider
                        }
                    }
                }
            }

            Text("Cuatro ajustes de ejemplo. Se guardan solo en la sesión de la demo y no tocan el sistema.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            PrimaryButton("Guardar ajustes", systemImage: "checkmark.seal.fill") {
                state.saveGestalt()
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(height: 0.5)
    }
}
