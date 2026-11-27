import SwiftUI

/// Aviso flotante tipo píldora.
struct ToastPill: View {
    let message: ToastMessage

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: message.style.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(message.style.tint)
            Text(message.text)
                .font(Typography.captionStrong)
                .foregroundStyle(Color.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .background(Tokens.color(hex: 0x16121C).opacity(0.92), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
