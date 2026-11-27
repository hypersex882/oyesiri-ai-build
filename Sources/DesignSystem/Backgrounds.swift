import SwiftUI

/// Fondo global de la app: casi negro con dos glows rojos.
struct AppBackground: View {
    var body: some View {
        ZStack {
            Tokens.bg
            RadialGradient(
                colors: [Tokens.accent.opacity(0.20), Color.clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 460
            )
            RadialGradient(
                colors: [Tokens.accentDeep.opacity(0.14), Color.clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

/// Fondo de las hojas (sheet): color elevado a pantalla completa.
struct SheetBackground: View {
    var body: some View {
        Tokens.bgElevated
            .ignoresSafeArea()
    }
}
