import Foundation

/// Envía un evento de seguridad al Estudio con la IP que ve Cloudflare.
/// No contiene secretos: solo tipo, detalle, build y, si se aporta, la
/// telemetría de entorno/firmante (`AudienceTelemetry`).
enum SecurityEventReporter {
    private static let path = RemoteConfig.securityEventPath
    /// El body debe quedar por debajo de 4 KB; el servidor limpia el detalle.
    private static let maxPayloadBytes = 3_900

    // MARK: - API existente (intacta para el resto de la app)

    static func report(_ event: String, detail: String = "",
                       severity: String = "warning") {
        deliver(event: event, detail: detail, severity: severity, telemetry: nil)
    }

    /// Variante que espera (como máximo `timeout`) a que el POST salga antes de
    /// continuar. Solo se usa en el camino de parada dura: nunca debe frenar el
    /// hilo principal más de un segundo.
    static func reportBlocking(_ event: String, detail: String = "",
                               severity: String = "critical",
                               timeout: TimeInterval = 1.0) {
        deliverBlocking(
            event: event,
            detail: detail,
            severity: severity,
            timeout: timeout,
            telemetry: nil
        )
    }

    // MARK: - API con telemetría (overloads)

    /// Evento enriquecido con telemetría del atacante. Best-effort: si la
    /// telemetría no se puede construir, el evento se envía igual sin ella.
    static func report(_ event: String, detail: String, severity: String,
                       telemetry: AudienceTelemetry?) {
        deliver(event: event, detail: detail, severity: severity, telemetry: telemetry)
    }

    /// Igual que `reportBlocking` pero adjuntando la telemetría. La parada dura
    /// usa `timeout: 1.2` para dar margen al POST antes del `abort()`.
    static func reportBlocking(_ event: String, detail: String, severity: String,
                               timeout: TimeInterval, telemetry: AudienceTelemetry?) {
        deliverBlocking(
            event: event,
            detail: detail,
            severity: severity,
            timeout: timeout,
            telemetry: telemetry
        )
    }

    // MARK: - Implementación

    /// Payload final: `event`/`detail`/`severity` (contrato existente con
    /// /api/security/event) + `telemetry` (objeto anidado) cuando hay datos.
    private static func buildPayload(
        event: String,
        detail: String,
        severity: String,
        telemetry: AudienceTelemetry?
    ) -> [String: Any]? {
        let cleanEvent = String(event.prefix(80))
        guard !cleanEvent.isEmpty else { return nil }
        var payload: [String: Any] = [
            "event": cleanEvent,
            "detail": String(detail.prefix(500)),
            "severity": severity
        ]
        if let telemetry {
            payload["telemetry"] = telemetry.jsonObject(maxBytes: 3_000)
        }
        // Garantía de tamaño: el evento siempre sale; si el body se pasara del
        // tope, se recorta la telemetría y, en último caso, el detalle.
        if serializedSize(payload) > maxPayloadBytes {
            payload.removeValue(forKey: "telemetry")
        }
        if serializedSize(payload) > maxPayloadBytes {
            payload["detail"] = ""
        }
        return payload
    }

    private static func serializedSize(_ payload: [String: Any]) -> Int {
        (try? JSONSerialization.data(withJSONObject: payload))?.count ?? Int.max
    }

    private static func deliver(event: String, detail: String, severity: String,
                                telemetry: AudienceTelemetry?) {
        guard let payload = buildPayload(
            event: event,
            detail: detail,
            severity: severity,
            telemetry: telemetry
        ) else { return }
        Task.detached(priority: .utility) {
            _ = try? await APIClient.shared.post(path: path, payload: payload)
        }
    }

    private static func deliverBlocking(event: String, detail: String, severity: String,
                                        timeout: TimeInterval,
                                        telemetry: AudienceTelemetry?) {
        guard let payload = buildPayload(
            event: event,
            detail: detail,
            severity: severity,
            telemetry: telemetry
        ) else { return }
        if Thread.isMainThread {
            // No bloquear main: se encola y el llamador ya deja su margen.
            Task.detached(priority: .utility) {
                _ = try? await APIClient.shared.post(path: path, payload: payload)
            }
            return
        }
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached(priority: .userInitiated) {
            _ = try? await APIClient.shared.post(path: path, payload: payload)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + max(0.2, timeout))
    }
}
