# Motor de inyección (Fase 2)

Este documento describe el motor real que aplica y restaura los parches en Free
Fire. El código es **GPLv3** (ver `THIRD-PARTY-NOTICES.md` y
`LICENSE-GPLv3.txt`).

## Cómo funciona

1. El usuario elige **Aim** y **Holo Arma**. La app pide al servidor los
   paquetes `.3106` (AIM y Holo).
2. Los paquetes se mantienen **solo en memoria**. La app decodifica el paquete,
   resuelve el contenedor de Free Fire, **respalda los archivos originales** y
   deja el estado **LISTO**. Esto ocurre antes de la partida (prefetch), para
   que ACTIVAR sea rápido.
3. Al pulsar **ACTIVAR** (idealmente al 40% de carga) el motor **solo escribe**
   los reemplazos con `bad_query`/`worse_query` + MCM. Tarda muy poco y verifica
   SHA-256 de cada archivo escrito.
4. Al pulsar **DESACTIVAR** (en el lobby) el motor restaura los originales
   desde el backup, verifica los hashes y borra backup + journal.
5. Si la app se cierra con parches activos, al volver a abrir **restaura
   automáticamente** el estado original antes de continuar.

## Compatibilidad

| iOS | Backend | Requisito de firma |
|---|---|---|
| 26.0 – 26.6.1 | `bad_query` | Ninguno especial (ESign/GBox normal) |
| 26.7 – 27.2 | `worse_query` | **App Group** en el perfil de firma |
| 27.3 beta 1 | `worse_query` | **App Group** en el perfil de firma |
| 27.3 final o superior | parcheado por Apple | No soportado |

Si aparece **NO COMPATIBLE** en iOS 26.7+ hay que firmar con un perfil que
incluya App Groups (App ID explícito, no wildcard). En iOS 26.0–26.6.1 no hace
falta.

## Flujo de uso en el iPhone

1. Abre OYE SIRI con la licencia validada.
2. Elige Aim y Holo Arma. Espera a que la barra diga **LISTO**.
3. Abre Free Fire. Cuando la carga vaya por el **40%**, vuelve a OYE SIRI y
   pulsa **ACTIVAR** (o di «activar» si la voz está encendida).
4. Juega. Al llegar al **lobby**, pulsa **DESACTIVAR** (o di «desactivar»)
   para restaurar los originales antes de la siguiente partida.
5. Comprueba que la barra diga **DESACTIVADO**.

## Errores frecuentes

| Mensaje | Causa / solución |
|---|---|
| NO COMPATIBLE · iOS 26.x sin App Group | Firmar con perfil que incluya App Groups (26.7+). |
| No se encontró el contenedor de … | Free Fire no está instalado o cambió el bundle ID. |
| No se pudo obtener acceso al contenedor | El perfil no conserva el App Group o el backend falló. |
| Paquete del servidor no válido | El servidor devolvió algo que no es un `.3106` o está protegido con contraseña. |
| Formato no válido | El paquete no tiene el magic `3105PATCH`. |

## Riesgos

- Modificar archivos de Free Fire puede provocar **baneo de la cuenta**. Usa una
  cuenta desechable para las pruebas y acepta el riesgo.
- El primer build con motor real debe probarse en el dispositivo; si algo falla,
  envía el mensaje exacto que muestra la app.
- GPLv3: el binario distribuido con este motor debe ir acompañado del código
  fuente. El release incluye `app-ios.zip` con todo el proyecto.

## Estructura del código

- `Sources/Engine/Exploit/` — `bad_query`, `worse_query`, `mcm_bridge` (GPLv3).
- `Sources/Engine/ExploitSupport.swift` — selección de backend y grants.
- `Sources/Engine/ContainerResolver.swift` — bundle ID → contenedor.
- `Sources/Engine/Patch/PatchPackageCodec.swift` — lectura del `.3106`.
- `Sources/Engine/PatchEngine.swift` — prepare/activate/restore con journal y
  backups.
- `Sources/App/AppState.swift` — prefetch, ACTIVAR/DESACTIVAR y voz.
