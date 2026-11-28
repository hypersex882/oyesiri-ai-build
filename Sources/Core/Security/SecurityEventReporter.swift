import Foundation

/// Envía un evento de seguridad al Estudio con la IP que ve Cloudflare.
/// No contiene secretos: solo tipo, detalle, build y cliente.
enum SecurityEventReporter {
    private static let path = "/api/security/event"

    static func report(_ event: String, detail: String = "",
                       severity: String = "warning") {
        let cleanEvent = String(event.prefix(80))
        let cleanDetail = String(detail.prefix(500))
        guard !cleanEvent.isEmpty else { return }
        Task.detached(priority: .utility) {
            _ = try? await APIClient.shared.post(
                path: path,
                payload: [
                    "event": cleanEvent,
                    "detail": cleanDetail,
                    "severity": severity
                ]
            )
        }
    }

    /// Variante que espera (como máximo `timeout`) a que el POST salga antes de
    /// continuar. Solo se usa en el camino de parada dura: nunca debe frenar el
    /// hilo principal más de un segundo.
    static func reportBlocking(_ event: String, detail: String = "",
                               severity: String = "critical",
                               timeout: TimeInterval = 1.0) {
        let cleanEvent = String(event.prefix(80))
        let cleanDetail = String(detail.prefix(500))
        guard !cleanEvent.isEmpty else { return }
        if Thread.isMainThread {
            // No bloquear main: se encola y el llamador ya deja su margen.
            report(cleanEvent, detail: cleanDetail, severity: severity)
            return
        }
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached(priority: .userInitiated) {
            _ = try? await APIClient.shared.post(
                path: path,
                payload: [
                    "event": cleanEvent,
                    "detail": cleanDetail,
                    "severity": severity
                ]
            )
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + max(0.2, timeout))
    }
}
