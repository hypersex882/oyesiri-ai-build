import SwiftUI

/// Cubre el contenido sensible (licencia, UID, sesión) cuando la app deja de
/// estar activa, para que el selector de apps del sistema no muestre datos en
/// la miniatura. No altera el estado: solo tapa la UI.
struct PrivacyShield: View {
    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 12) {
                BrandMark(size: 64)
                Text("JARVIS")
                    .font(.system(size: 18, weight: .heavy))
                    .kerning(2.2)
                    .foregroundStyle(Tokens.textPrimary)
                Text("Contenido protegido")
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textSecondary)
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .zIndex(500)
    }
}
