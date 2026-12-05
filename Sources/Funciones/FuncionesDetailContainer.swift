import SwiftUI

/// Contenedor de las pantallas internas de Funciones (Dispositivo, Diagnóstico,
/// Limpiador, Estadísticas, Probador).
///
/// Se muestra como capa propia del shell, SIN `NavigationStack` y desde la
/// 0.10.26 tampoco como `fullScreenCover`: no hay presentación del sistema ni
/// controlador de navegación, así que ningún gesto arrastra la pantalla (iOS 27
/// permitía moverla en cualquier dirección). La salida es el botón «Atrás».
struct FuncionesDetailContainer<Content: View>: View {
    let title: String
    let onClose: () -> Void
    let content: Content

    init(title: String, onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.onClose = onClose
        self.content = content()
    }

    var body: some View {
        ZStack {
            AppBackground()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 10) {
                Button(action: onClose) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                        Text("Atrás")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(Tokens.textPrimary)
                    .padding(.vertical, 10)
                    .padding(.trailing, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Volver a Funciones")

                Spacer(minLength: 8)

                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                // Espacio simétrico para que el título quede centrado.
                Color.clear.frame(width: 58, height: 1)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 4)
            .background(Tokens.bg.opacity(0.98))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Tokens.separator)
                    .frame(height: 0.5)
            }
        }
    }
}
