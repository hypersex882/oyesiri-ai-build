import SwiftUI

/// Hoja con las prendas equipadas reales de la cuenta de Free Fire.
/// Distingue lo que ya tiene malla 3D de lo que aÃºn no (catÃ¡logo en ampliaciÃ³n).
struct EquippedClothesSheet: View {
    let clothes: [FFClothing]
    let renderableCount: Int
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    private func t(_ key: String) -> String { L10n.t(key, language) }

    private var pendingCount: Int { max(0, clothes.count - renderableCount) }

    private var slotNames: [String: String] {
        [
            "top": t("Parte superior"),
            "bottom": t("Parte inferior"),
            "feet": t("Calzado"),
            "head": t("Cabeza / pelo"),
            "face": t("Cara"),
            "bundle": t("Accesorio"),
            "character": t("Personaje"),
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "tshirt.fill")
                            .foregroundStyle(AimEnterprise.greenHi)
                        Text(t("Prendas equipadas en tu cuenta de Free Fire"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Tokens.textPrimary)
                        Spacer(minLength: 0)
                    }

                    Text(t("El preview 3D pinta las prendas que ya tienen malla disponible. Las demÃ¡s se irÃ¡n aÃ±adiendo al catÃ¡logo."))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(clothes) { item in
                        row(item)
                    }

                    if pendingCount > 0 {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Tokens.warning)
                            Text("\(pendingCount) Â· " + t("prendas sin malla 3D todavÃ­a."))
                                .font(Typography.caption)
                                .foregroundStyle(Tokens.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(16)
            }
            .background(Tokens.bg.ignoresSafeArea())
            .navigationTitle(t("Ropa equipada"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(t("Cerrar")) { dismiss() }
                        .foregroundStyle(Tokens.textSecondary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ item: FFClothing) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.renderable ? "cube.fill" : "cube.transparent")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(item.renderable ? AimEnterprise.greenHi : Tokens.textTertiary)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name.isEmpty ? item.id : item.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(slotNames[item.type.lowercased()] ?? item.type.uppercased())
                    Text("Â·")
                    Text(item.id)
                        .font(.system(size: 9.5, design: .monospaced))
                }
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(Tokens.textTertiary)
            }

            Spacer(minLength: 0)

            Text(item.renderable ? t("3D") : t("SIN MALLA"))
                .font(.system(size: 8.5, weight: .heavy))
                .kerning(0.6)
                .foregroundStyle(item.renderable ? AimEnterprise.greenHi : Tokens.textTertiary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    (item.renderable ? AimEnterprise.greenHi : Tokens.textTertiary).opacity(0.10),
                    in: Capsule()
                )
        }
        .padding(10)
        .background(Tokens.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
