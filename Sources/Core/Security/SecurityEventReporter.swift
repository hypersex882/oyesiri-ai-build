import Foundation

/// Envía un evento de seguridad al Estudio con la IP que ve Cloudflare.
/// No contiene secretos: solo tipo, detalle, build y cliente.
enum SecurityEventReporter {
    static func report(_ event: String, detail: String = "",
                       severity: String = "warning") {
        let cleanEvent = String(event.prefix(80))
        let cleanDetail = String(detail.prefix(500))
        guard !cleanEvent.isEmpty else { return }
        Task.detached(priority: .utility) {
            _ = try? await APIClient.shared.post(
                path: "/api/security/event",
                payload: [
                    "event": cleanEvent,
                    "detail": cleanDetail,
                    "severity": severity
                ]
            )
        }
    }
}
