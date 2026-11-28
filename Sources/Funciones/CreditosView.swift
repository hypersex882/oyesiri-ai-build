import SwiftUI
import UIKit

/// Pantalla «Créditos» de la pestaña Funciones: atribuciones de los
/// componentes GPL de 3106, aviso legal y copia de los avisos al portapapeles.
struct CreditosView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    private let noticeText = "JARVIS es un producto independiente. No está afiliado a Garena ni a los autores de 3106. El motor derivado es GPLv3 y su fuente está disponible con este binario."

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SectionLabel(text: "COMPONENTES Y ATRIBUCIONES")
                creditsCard
                SectionLabel(text: "LICENCIA Y USO")
                legalCard
                WarningBanner(text: noticeText)
                actions
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Créditos")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Lista de créditos

    private var creditsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(FuncionesCredits.all.enumerated()), id: \.offset) { item in
                    creditRow(item.element)
                    if item.offset < FuncionesCredits.all.count - 1 {
                        Divider().overlay(Tokens.separator)
                    }
                }
            }
        }
    }

    private func creditRow(_ entry: FuncionesCredits.Entry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.title)
                    .font(Typography.rowTitle)
                    .foregroundStyle(Tokens.textPrimary)
                Spacer(minLength: 6)
                if let rawURL = entry.url, let url = URL(string: rawURL) {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            Text("ABRIR")
                                .font(Typography.micro)
                                .kerning(0.8)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(Tokens.accentHi)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Tokens.accentSoft, in: Capsule())
                        .overlay(Capsule().strokeBorder(Tokens.accentHi.opacity(0.30), lineWidth: 1))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(entry.detail)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Licencia

    private var legalCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("GPL-3.0-or-later")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.3)
                    .foregroundStyle(Tokens.accent)
                Text(FuncionesCredits.legal)
                    .font(Typography.caption)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().overlay(Tokens.separator)
                HStack(spacing: 8) {
                    Text("JARVIS")
                        .font(Typography.captionStrong)
                        .foregroundStyle(Tokens.textSecondary)
                    Spacer(minLength: 6)
                    Text("v" + AppVersion.text)
                        .font(Typography.mono)
                        .foregroundStyle(Tokens.textTertiary)
                }
            }
        }
    }

    // MARK: - Acciones

    private var actions: some View {
        VStack(spacing: 10) {
            PrimaryButton("Copiar avisos", systemImage: "doc.on.doc") {
                copyNotices()
            }
        }
        .padding(.top, 4)
    }

    private var footer: some View {
        VStack(spacing: 3) {
            Text("3106 3.2.8 · GPLv3")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
            Text("Atribuciones de terceros incluidas en este binario")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private func copyNotices() {
        UIPasteboard.general.string = noticesText
        state.showToast("Avisos copiados al portapapeles", style: .success)
    }

    // MARK: - Texto copiable

    private var noticesText: String {
        var lines: [String] = []
        lines.append("JARVIS · AVISOS LEGALES Y ATRIBUCIONES")
        lines.append("Versión de la app: " + AppVersion.text)
        lines.append("")
        lines.append("COMPONENTES")
        for entry in FuncionesCredits.all {
            lines.append(entry.title)
            lines.append(entry.detail)
            if let url = entry.url {
                lines.append(url)
            }
            lines.append("")
        }
        lines.append("LICENCIA")
        lines.append(FuncionesCredits.legal)
        lines.append("")
        lines.append("AVISO")
        lines.append(noticeText)
        return lines.joined(separator: "\n")
    }
}
