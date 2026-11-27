import SwiftUI

/// Contenedor estándar de las hojas: grabber, cabecera con cerrar y contenido.
struct SheetShell<Content: View>: View {
    private let title: String
    private let onClose: () -> Void
    private let content: Content

    init(title: String, onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.onClose = onClose
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Tokens.stroke)
                .frame(width: 38, height: 5)
                .padding(.top, 9)

            HStack(spacing: 8) {
                Text(title)
                    .font(Typography.cardTitle)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar")
            }
            .padding(.horizontal, 18)
            .padding(.top, 2)

            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    content
                }
                .padding(.horizontal, 18)
                .padding(.top, 4)
                .padding(.bottom, 26)
            }
            .scrollIndicators(.hidden)
        }
        .background {
            Tokens.bgElevated
                .ignoresSafeArea()
        }
    }
}
