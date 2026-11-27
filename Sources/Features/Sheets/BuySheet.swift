import SwiftUI
import UIKit

/// Hoja de compra de clave (demostración, sin abrir WhatsApp).
struct BuySheet: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SheetShell(title: "Comprar una clave", onClose: { state.dismissSheet() }) {
            GlassCard {
                VStack(spacing: 12) {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Tokens.accentHi)
                        .frame(width: 46, height: 46)
                        .background(Tokens.accentSoft, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    Text("En la app real este botón abre WhatsApp con el equipo de soporte para comprar una clave.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }

            PrimaryButton("Copiar mensaje (demo)", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = "Hola, quiero una clave de OYE SIRI. (mensaje de demostración)"
                state.showToast("Mensaje copiado", style: .success)
            }

            SecondaryButton("Volver", systemImage: "chevron.left") {
                state.present(.license)
            }

            Text("Esta demo no envía mensajes ni abre aplicaciones externas.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
