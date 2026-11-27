import SwiftUI

/// Marca de JARVIS: las tres capas de cristal sobre una baldosa grafito.
struct BrandMark: View {
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.16, green: 0.16, blue: 0.19),
                            Color(red: 0.025, green: 0.025, blue: 0.035)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Image("JarvisLogo")
                .resizable()
                .scaledToFill()
                .frame(width: size * 0.96, height: size * 0.96)
                .blendMode(.screen)
                .padding(size * 0.02)

            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Tokens.accent.opacity(0.85),
                            Color.white.opacity(0.16),
                            Tokens.accent.opacity(0.30)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(0.8, size * 0.018)
                )
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous))
        .compositingGroup()
        .shadow(color: Tokens.accent.opacity(0.48), radius: size * 0.30, x: 0, y: size * 0.14)
        .accessibilityHidden(true)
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
