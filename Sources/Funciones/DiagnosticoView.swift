import SwiftUI
import UIKit

/// Pantalla «Diagnóstico» de la pestaña Funciones: informe real del motor de
/// sandbox (backend, App Group, sonda, journal y seguridad) y reparación de la
/// caché de acceso de worse_query. Se empuja desde `FuncionesHubView`.
struct DiagnosticoView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject private var engine = FuncionesEngine.shared

    @State private var confirmReset = false

    private var report: SandboxReport? { engine.diagnostics }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                statusCard
                if let report {
                    if !report.probeOK {
                        repairBanner
                    }
                    reportCard(report)
                    if !report.notes.isEmpty {
                        notesCard(report.notes)
                    }
                }
                actions
                footer
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Diagnóstico")
        .navigationBarTitleDisplayMode(.inline)
        .task { await engine.runDiagnostics() }
        .confirmationDialog(
            "¿Reiniciar la caché de acceso?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Reiniciar caché", role: .destructive) {
                resetAccessCache()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se invalida la sonda de 30 s y se reintenta el swap de Library/Caches del motor. No borra datos de las apps.")
        }
    }

    // MARK: - Estado

    private var statusCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("DIAGNÓSTICO DEL MOTOR")
                        .font(.system(size: 10, weight: .heavy))
                        .kerning(1.3)
                        .foregroundStyle(Tokens.accent)
                    Spacer(minLength: 6)
                    statePill
                }
                if engine.isWorkingDiagnostics {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(Tokens.accent)
                        Text("Sondeando backend, mapa de contenedores y journal…")
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else if let report {
                    Text("Última pasada · " + Formatting.timestamp(report.generatedAt))
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                } else {
                    Text("Sin datos todavía. El diagnóstico se ejecuta al abrir la pantalla.")
                        .font(Typography.caption)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var statePill: some View {
        if let report {
            StatusPill(text: report.probeOK ? "OK" : "FALLA", kind: report.probeOK ? .ok : .bad)
        } else {
            StatusPill(text: "SIN DATOS", kind: .muted)
        }
    }

    private var repairBanner: some View {
        WarningBanner(
            text: "La prueba de acceso falló. Pulsa «Reiniciar caché de acceso» para reintentar el swap de Library/Caches y volver a sondear. Si persiste, revisa la firma con App Group."
        )
    }

    // MARK: - Informe

    private func reportCard(_ report: SandboxReport) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("INFORME DEL SANDBOX")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.3)
                    .foregroundStyle(Tokens.accent)
                Divider().overlay(Tokens.separator)
                Group {
                    diagRow("BACKEND", report.backend, monospaced: true)
                    diagRow("DETALLE", report.backendDetail)
                    diagRow("APP GROUP", report.appGroup, monospaced: true)
                    diagRow("GROUP DISP.", report.appGroupAvailable ? "sí" : "no")
                    diagRow("MAPA IDs", "\(report.identifierMapCount)", monospaced: true)
                }
                Group {
                    diagRow("CONTENEDORES", "\(report.containerCount)", monospaced: true)
                    diagRow("JOURNAL", report.journalState)
                    diagRow("SEGURIDAD", report.securityState)
                    diagRow("SISTEMA", report.systemLine)
                    diagRow("GENERADO", Formatting.timestamp(report.generatedAt), monospaced: true)
                }
            }
        }
    }

    private func notesCard(_ notes: [String]) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("NOTAS")
                    .font(.system(size: 10, weight: .heavy))
                    .kerning(1.3)
                    .foregroundStyle(Tokens.accent)
                ForEach(Array(notes.enumerated()), id: \.offset) { item in
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: noteIconName(item.element))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(noteTint(item.element))
                        Text(item.element)
                            .font(Typography.caption)
                            .foregroundStyle(Tokens.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    // MARK: - Acciones

    private var actions: some View {
        VStack(spacing: 10) {
            PrimaryButton("Actualizar diagnóstico", systemImage: "stethoscope") {
                runDiagnostics()
            }
            .opacity(engine.isWorkingDiagnostics ? 0.55 : 1)
            .disabled(engine.isWorkingDiagnostics)
            SecondaryButton("Probar acceso", systemImage: "hand.raised.fill") {
                probeAccess()
            }
            SecondaryButton("Reiniciar caché de acceso", systemImage: "arrow.triangle.2.circlepath") {
                confirmReset = true
            }
            SecondaryButton("Copiar diagnóstico", systemImage: "doc.on.doc") {
                copyDiagnostics()
            }
        }
        .padding(.top, 4)
    }

    private var footer: some View {
        VStack(spacing: 3) {
            Text("Motor 3106 3.2.8 · GPLv3")
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
            Text("JARVIS v" + AppVersion.text)
                .font(Typography.caption)
                .foregroundStyle(Tokens.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    // MARK: - Acciones del motor

    private func runDiagnostics() {
        Task { await engine.runDiagnostics() }
    }

    private func probeAccess() {
        let ok = SupportPolicy.probeCached(force: true)
        state.showToast(
            ok ? "Acceso correcto" : "La prueba de acceso falló",
            style: ok ? .success : .error
        )
    }

    private func resetAccessCache() {
        let repaired = engine.resetAccessCache()
        state.showToast(
            repaired ? "Caché de acceso reiniciada" : "No se pudo reiniciar la caché de acceso",
            style: repaired ? .success : .info
        )
        Task { await engine.runDiagnostics() }
    }

    private func copyDiagnostics() {
        guard engine.diagnostics != nil else {
            state.showToast("Ejecuta primero el diagnóstico", style: .info)
            return
        }
        UIPasteboard.general.string = diagnosticsText
        state.showToast("Diagnóstico copiado", style: .success)
    }

    // MARK: - Filas y notas

    private func diagRow(_ title: String, _ value: String, monospaced: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .kerning(1.2)
                .foregroundStyle(Tokens.textTertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(
                    monospaced
                        ? .system(size: 12, weight: .semibold, design: .monospaced)
                        : .system(size: 12, weight: .semibold)
                )
                .foregroundStyle(Tokens.textPrimary)
                .multilineTextAlignment(.trailing)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
        }
    }

    private func noteIconName(_ note: String) -> String {
        let lowered = note.lowercased()
        if lowered.contains("correcto") { return "checkmark.circle.fill" }
        if lowered.contains("falló") ||
            lowered.contains("no devolvió") ||
            lowered.contains("no tiene") ||
            lowered.contains("no soportado") ||
            lowered.contains("revisa") {
            return "exclamationmark.triangle.fill"
        }
        return "info.circle.fill"
    }

    private func noteTint(_ note: String) -> Color {
        let lowered = note.lowercased()
        if lowered.contains("correcto") { return Tokens.success }
        if lowered.contains("falló") ||
            lowered.contains("no devolvió") ||
            lowered.contains("no tiene") ||
            lowered.contains("no soportado") ||
            lowered.contains("revisa") {
            return Tokens.warning
        }
        return Tokens.textSecondary
    }

    // MARK: - Texto copiable

    private var diagnosticsText: String {
        guard let report else {
            return "JARVIS · DIAGNÓSTICO\nSin datos: ejecuta el diagnóstico."
        }
        var lines: [String] = []
        let groupAvailability = report.appGroupAvailable ? "sí" : "no"
        let probeLabel = report.probeOK ? "OK" : "FALLA"
        lines.append("JARVIS · DIAGNÓSTICO DEL MOTOR")
        lines.append("Generado: " + Formatting.timestamp(report.generatedAt))
        lines.append("Backend: " + report.backend)
        lines.append("Detalle: " + report.backendDetail)
        lines.append("App Group: " + report.appGroup)
        lines.append("App Group disponible: " + groupAvailability)
        lines.append("Sonda: " + probeLabel)
        lines.append("Mapa de identificadores: " + String(report.identifierMapCount))
        lines.append("Contenedores: " + String(report.containerCount))
        lines.append("Journal: " + report.journalState)
        lines.append("Seguridad: " + report.securityState)
        lines.append("Sistema: " + report.systemLine)
        if !report.notes.isEmpty {
            lines.append("")
            lines.append("NOTAS")
            for note in report.notes {
                lines.append("- " + note)
            }
        }
        return lines.joined(separator: "\n")
    }
}
