import SwiftUI

/// Hoja de confirmación de acciones con riesgo.
struct RiskSheet: View {
    let request: RiskRequest
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: request.title, onClose: { state.dismissSheet() }) {
            WarningBanner(text: request.message)

            HStack(spacing: 9) {
                PrimaryButton(request.confirmTitle) {
                    state.confirmRisk(request)
                }
                SecondaryButton("Ahora no") {
                    state.dismissSheet()
                }
            }

            Text("Puedes cancelar sin consecuencias: esta demo no escribe nada.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
