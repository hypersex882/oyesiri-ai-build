import SwiftUI

/// Marca dibujada por completo en SwiftUI: baldosa roja + tres barras.
struct BrandMark: View {
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(Tokens.logoGradient)
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8)
            HStack(alignment: .center, spacing: size * 0.085) {
                bar(height: size * 0.28)
                bar(height: size * 0.46)
                bar(height: size * 0.34)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Tokens.accent.opacity(0.45), radius: size * 0.32, x: 0, y: size * 0.16)
        .accessibilityHidden(true)
    }

    private func bar(height: CGFloat) -> some View {
        Capsule()
            .fill(Color.white)
            .frame(width: max(2, size * 0.075), height: height)
    }
}

/// Wordmark «JARVIS»: JAR en blanco, VIS en degradado rojo.
struct Wordmark: View {
    var size: CGFloat = 22

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: size * 0.05) {
            Text("JAR")
                .font(.system(size: size, weight: .heavy))
                .foregroundStyle(Tokens.textPrimary)
            Text("VIS")
                .font(.system(size: size, weight: .heavy))
                .foregroundStyle(Tokens.wordmarkGradient)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("JARVIS")
    }
}

/// Lockup completo: baldosa + wordmark.
struct BrandLockup: View {
    var size: CGFloat = 24
    var showsMark: Bool = true

    var body: some View {
        HStack(spacing: size * 0.34) {
            if showsMark {
                BrandMark(size: size * 1.5)
            }
            Wordmark(size: size)
        }
    }
}
