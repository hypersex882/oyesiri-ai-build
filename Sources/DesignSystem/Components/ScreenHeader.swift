import SwiftUI

/// Cabecera estándar de JARVIS: eyebrow, título, subtítulo y acción derecha.
struct ScreenHeader<Trailing: View>: View {
    private let eyebrow: String?
    private let title: String
    private let subtitle: String?
    private let tint: Color
    private let trailing: Trailing

    init(
        eyebrow: String? = nil,
        title: String,
        subtitle: String? = nil,
        tint: Color = Tokens.accentHi,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.tint = tint
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if let eyebrow, !eyebrow.isEmpty {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(tint)
                            .frame(width: 5, height: 5)
                            .shadow(color: tint.opacity(0.75), radius: 4)
                        Text(eyebrow.uppercased())
                            .font(Typography.micro)
                            .kerning(1.6)
                            .foregroundStyle(tint)
                            .lineLimit(1)
                    }
                }
                Text(title)
                    .font(Typography.screenTitle)
                    .foregroundStyle(Tokens.textPrimary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            trailing
        }
        .padding(.top, 6)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String, subtitle: String? = nil, tint: Color = Tokens.accentHi) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, tint: tint) {
            EmptyView()
        }
    }
}
