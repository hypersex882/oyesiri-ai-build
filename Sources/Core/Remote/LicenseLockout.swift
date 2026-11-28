import Foundation

/// Bloqueo temporal persistente tras un intento de licencia rechazado.
///
/// Se guarda en el Keychain de la app (no en UserDefaults) para que sobreviva a
/// cerrar y reabrir la app y, en la medida en que iOS lo permite, a una
/// reinstalación. No guarda la clave ni datos del usuario: solo la fecha de
/// desbloqueo, el motivo y un contador de intentos.
///
/// Se registra con el PRIMER intento fallido definitivo (formato interno
/// inválido, `invalidKey` o `notFound`) y bloquea 20 minutos. Los errores de red
/// o de servidor que no sean un rechazo de clave no cuentan. Si el servidor
/// responde `rate_limited` con `retry`, se usa ese tiempo con un mínimo de
/// 1200 s. El reloj es el del dispositivo (`Date()`): si el usuario lo manipula
/// puede acortar la espera; el servidor sigue siendo el autoritativo.
enum LicenseLockout {
    /// 20 minutos (1200 s) de espera tras un intento fallido definitivo.
    static let duration: TimeInterval = 1200

    private enum Keys {
        static let until = "license.lockout.until"
        static let remaining = "license.lockout.remaining"
        static let uptime = "license.lockout.uptime"
        static let reason = "license.lockout.reason"
        static let failures = "license.lockout.fails"
    }

    /// Estado del bloqueo activo.
    struct Status {
        /// Fin efectivo según el reloj actual.
        let until: Date
        /// Segundos que quedan (siempre mayor que 0).
        let remaining: TimeInterval
        let reason: String
        let failures: Int
    }

    /// Bloqueo activo ahora mismo, o nil (limpia el estado si ya expiró).
    static func current() -> Status? {
        guard let untilValue = KeychainStore.string(for: Keys.until),
              let untilEpoch = TimeInterval(untilValue),
              let remainingValue = KeychainStore.string(for: Keys.remaining),
              let storedRemaining = TimeInterval(remainingValue) else {
            return nil
        }
        let now = Date()
        var effective = untilEpoch - now.timeIntervalSince1970

        // Anti-bypass del reloj dentro del mismo arranque: adelantar la hora
        // acorta Date(), pero `systemUptime` sigue corriendo. Tras reiniciar el
        // uptime se reinicia y manda Date() (aceptado: el servidor decide).
        if let uptimeValue = KeychainStore.string(for: Keys.uptime),
           let storedUptime = TimeInterval(uptimeValue), storedUptime > 0 {
            let currentUptime = ProcessInfo.processInfo.systemUptime
            if currentUptime >= storedUptime {
                effective = max(effective, storedRemaining - (currentUptime - storedUptime))
            }
        }

        guard effective > 0 else {
            clear()
            return nil
        }
        return Status(
            until: now.addingTimeInterval(effective),
            remaining: effective,
            reason: KeychainStore.string(for: Keys.reason) ?? "license",
            failures: failureCount
        )
    }

    /// Número de intentos fallidos acumulados (para telemetría, nunca la clave).
    static var failureCount: Int {
        Int(KeychainStore.string(for: Keys.failures) ?? "") ?? 0
    }

    /// Registra un intento fallido y devuelve el bloqueo resultante.
    ///
    /// - Parameters:
    ///   - reason: motivo interno corto (sin datos sensibles).
    ///   - minimum: espera mínima; para `rate_limited` es el `retry` del
    ///     servidor. Nunca por debajo de `duration` (1200 s).
    @discardableResult
    static func registerFailure(
        reason: String,
        minimum: TimeInterval = LicenseLockout.duration
    ) -> Status {
        let now = Date()
        let window = max(LicenseLockout.duration, minimum)
        let until = now.addingTimeInterval(window)
        let failures = failureCount + 1
        _ = KeychainStore.setString(String(until.timeIntervalSince1970), for: Keys.until)
        _ = KeychainStore.setString(String(window), for: Keys.remaining)
        _ = KeychainStore.setString(String(ProcessInfo.processInfo.systemUptime), for: Keys.uptime)
        _ = KeychainStore.setString(String(reason.prefix(40)), for: Keys.reason)
        _ = KeychainStore.setString(String(failures), for: Keys.failures)
        return Status(until: until, remaining: window, reason: reason, failures: failures)
    }

    /// Cuenta atrás para la interfaz, por ejemplo: «Demasiados intentos. Espera 19:59».
    static func message(remaining: TimeInterval) -> String {
        let total = max(0, Int(remaining.rounded(.up)))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "Demasiados intentos. Espera %d:%02d", minutes, seconds)
    }

    /// Borra el bloqueo y el contador (solo tras validar la licencia con éxito).
    static func clear() {
        KeychainStore.delete(Keys.until)
        KeychainStore.delete(Keys.remaining)
        KeychainStore.delete(Keys.uptime)
        KeychainStore.delete(Keys.reason)
        KeychainStore.delete(Keys.failures)
    }
}
