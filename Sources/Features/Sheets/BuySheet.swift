import SwiftUI
import UIKit

/// Hoja de compra de clave: abre el WhatsApp real del equipo.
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
                    Text("Compra tu licencia directamente con el equipo por WhatsApp.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }

            PrimaryButton("Abrir WhatsApp", systemImage: "arrow.up.right") {
                if let url = ConfigLinks.whatsapp {
                    UIApplication.shared.open(url)
                }
            }

            SecondaryButton("Copiar mensaje", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = "Hola, quiero una clave de OYE SIRI."
                state.showToast("Mensaje copiado", style: .success)
            }

            SecondaryButton("Volver", systemImage: "chevron.left") {
                state.present(.license)
            }

            Text("La compra se gestiona por WhatsApp con el equipo de soporte.")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
