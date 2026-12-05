# Motor de inyección (0.4.5)

Este documento describe el motor real que aplica y restaura los parches en Free
Fire, endurecido en la **0.4.5** para paridad de comportamiento con 3106 3.2.8.
El código es **GPLv3** (ver `THIRD-PARTY-NOTICES.md` y `LICENSE-GPLv3.txt`).

## Cómo funciona

1. El usuario elige **Aim** y **Holo Arma**. La app pide al servidor los
   paquetes `.3106` (AIM y Holo) y los decodifica **solo en memoria**.
2. **Preparar** (`prepare`): resuelve el contenedor de Free Fire, **valida cada
   destino** (sin symlinks, sin duplicados, dentro del contenedor), **respalda
   los originales** con SHA-256 y escribe un **journal** con estado `prepared`
   (incluye el plan completo de directorios). No crea nada en el contenedor.
3. **ACTIVAR** (`activatePrepared`, idealmente al 40 % de carga):
   - comprueba que el contenedor es el mismo (huella `st_dev-st_ino` + SHA-256
     del path canónico) y que **nadie modificó los originales** entre preparar y
     activar (drift);
   - escribe el journal `applying` **antes** de la primera escritura;
   - crea los directorios que falten pidiendo grant del padre de cada uno;
   - escribe cada archivo con `SafeFileWriter` (in-place con
     `O_NOFOLLOW`/`fstat` de identidad/`fsync`; si el archivo no existía,
     staging + `rename`) y **verifica SHA-256 y tamaño**;
   - solo entonces marca `active`.
   Si algo falla: rollback verificado desde los backups; nunca se borran los
   backups antes de confirmar que el juego quedó restaurado.
4. **DESACTIVAR** (`restore`): inspecciona antes de tocar nada. Si el juego
   modificó algún archivo parcheado (o falta), **falla en cerrado** y pide
   confirmación explícita para restaurar igualmente. Antes de escribir guarda un
   snapshot del estado actual en `.recovery-<uuid>`; restaura en orden inverso
   verificando cada SHA-256; borra del journal/backups solo si todo quedó
   verificado.
5. Si la app se cierra con parches activos, al arrancar **restaura
   automáticamente** (`recoverIfNeeded`), incluida una sesión que quedó a medias
   en `applying`/`restoring`. Si la restauración no puede completarse, conserva
   journal + backups y lo informa en el log/aviso (nunca deja el juego a medias
   sin evidencia).
6. Los directorios creados por el parche solo se borran si quedaron **vacíos**;
   si el juego añadió archivos, se conservan.

## Estados del journal (schema 3)

`prepared | applying | active | restoring | restored | rolledBack`

- Journal atómico (`.tmp` + `fsync` + `rename`) en
  `Application Support/OyeSiriEngine/journal.json`; backups en
  `Application Support/OyeSiriEngine/Backups/<transacción>/<regla>.bak`.
- Migración automática del journal v2 de versiones anteriores (conserva backups
  y permite restaurar una sesión antigua).
- Journal corrupto: no se borra nada; se archiva en `Archived/<fecha>/` y se
  informa en Diagnóstico.

## Compatibilidad

| iOS | Backend | Requisito de firma |
|---|---|---|
| 26.0 – 26.6.1 | `bad_query` | Ninguno especial (ESign/GBox normal) |
| 26.7 – 26.7.2 | `worse_query` | **App Group** en el perfil de firma |
| 27.0 – 27.2 | `worse_query` | **App Group** en el perfil de firma |
| 27.3 beta 1 (`24C5037i`) | `worse_query` | **App Group** en el perfil de firma |
| 17.0–17.7.x / 18.0–18.7.1 | kernel | Incluida en la build única desde 0.10.25 · hay que pulsar **DESBLOQUEAR** en cada arranque |
| 16.x · 18.7.2+ · 26.6.2+ · 26.7.3+ · 27.3 otras builds · 27.4+ | — | **No soportado** (motivo visible en la app) |

La matriz es **fail-closed**: cualquier combinación no enumerada se rechaza con
su motivo. Si aparece **NO COMPATIBLE** en iOS 26.7+/27.x hay que firmar con un
perfil que incluya App Groups (App ID explícito, no wildcard).

## Flujo de uso en el iPhone

1. Abre OYE SIRI con la licencia validada.
2. Elige Aim y Holo Arma. Espera a que la barra diga **LISTO**.
3. Abre Free Fire. Cuando la carga vaya por el **40 %**, vuelve a OYE SIRI y
   pulsa **ACTIVAR** (o di «activar» si la voz está encendida).
4. Juega. Al llegar al **lobby**, pulsa **DESACTIVAR** (o di «desactivar»)
   para restaurar los originales antes de la siguiente partida.
5. Comprueba que la barra diga **DESACTIVADO**.

## Errores frecuentes

| Mensaje | Causa / solución |
|---|---|
| NO COMPATIBLE · iOS 26.x sin App Group | Firmar con perfil que incluya App Groups (26.7+). |
| No se encontró el contenedor de … | Free Fire no está instalado o cambió el bundle ID. |
| No se pudo obtener acceso al contenedor | El perfil no conserva el App Group o el backend falló (códigos -1…-9/-254 con detalle en Diagnóstico). |
| Paquete del servidor no válido | El servidor devolvió algo que no es un `.3106` o está protegido con contraseña. |
| Formato no válido | El paquete no tiene el magic `3105PATCH`. |
| El juego cambió N archivos de este parche | El destino se modificó tras activar: usa «Forzar restauración» en Paquetes/Diagnóstico si aceptas sobrescribirlo. |
| Una sesión anterior quedó a medias | Al arrancar se repara sola; si no, Diagnóstico → «Forzar restauración». |
| Estado imposible de restaurar (el juego borró/convirtió archivos) | Diagnóstico → «Archivar registro del motor»: mueve journal + backups a `Archived/` (no borra) y deja el motor libre para volver a preparar. |

## Riesgos

- Modificar archivos de Free Fire puede provocar **baneo de la cuenta**. Usa una
  cuenta desechable para las pruebas y acepta el riesgo.
- El primer build con motor endurecido debe probarse en dispositivo; si algo
  falla, envía el mensaje exacto de la app y el informe de Diagnóstico.
- GPLv3: el binario distribuido con este motor debe ir acompañado del código
  fuente. El release incluye `app-ios.zip` con todo el proyecto.

## Estructura del código

- `Sources/Engine/Exploit/` — `bad_query`, `worse_query`, `mcm_bridge` (GPLv3).
- `Sources/Engine/ExploitSupport.swift` — selección de backend, grants, sonda e
  invalidación de cachés de worse_query.
- `Sources/Engine/SupportPolicy.swift` — matriz exacta iOS/build/chip y
  reparación de la caché de acceso (`-5`).
- `Sources/Engine/ContainerResolver.swift` — bundle ID → contenedor.
- `Sources/Engine/Patch/PatchPackageCodec.swift` — lectura del `.3106`.
- `Sources/Engine/SafeFileWriter.swift` — escritura in-place verificada.
- `Sources/Engine/EngineTargetValidator.swift` — validación de rutas/symlinks.
- `Sources/Engine/GrantRetry.swift` — reintentos con re-grant.
- `Sources/Engine/PatchEngine.swift` — prepare/activate/restore/recover con
  journal v3, backups y verificación SHA-256.
- `Sources/Engine/FileReplace/FileReplaceService.swift` — reemplazo manual de
  archivos (ver `REEMPLAZO-DE-ARCHIVOS.md`).
- `Sources/App/AppState.swift` — prefetch, ACTIVAR/DESACTIVAR, voz y
  recuperación al arrancar.
