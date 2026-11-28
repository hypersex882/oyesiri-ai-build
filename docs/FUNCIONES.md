# Pestaña «Funciones» · herramientas reales sobre el motor

Build **0.4.5 (43)** · 2026-11-28 · Mantiene el diseño de JARVIS y añade el
**Reemplazo de archivos** real.

> Análisis de origen: `analisis-afs-2026-11-28/` (la IPA de referencia es 3106
> 3.2.8 build 33, GPL-3.0, la misma del motor de JARVIS).

## 1 · Qué es

La pestaña central **Funciones** reúne las herramientas del motor de JARVIS con
el diseño de JARVIS. Tab bar: **Aim · Holo Arma · Funciones · Skins · Config**.

| Herramienta | Archivos | Qué hace de verdad |
|---|---|---|
| **Dispositivo** | `Funciones/DispositivoView.swift` | Modelo/chip/iOS/build reales, matriz de compatibilidad por versión y build, estado del App Group, MobileGestalt de solo lectura (región, modelo, clase, build), licencia/UDID enmascarados. Copia de informe. |
| **Diagnóstico** | `Funciones/DiagnosticoView.swift` | Sonda de acceso real, mapa de contenedores, estado del journal y del blindaje, **informe de recuperación**, «Reiniciar caché de acceso» (swap de worse_query), **«Forzar restauración»** si una sesión quedó bloqueada y **«Archivar registro del motor»** (mueve journal+backups a `Archived/`, no borra) para estados imposibles de restaurar. Copia del informe. |
| **Limpiador** | `Funciones/LimpiadorView.swift` | Escaneo real de `Library/Caches` y `tmp` de los contenedores con presupuesto; selección por grupo (Todos/Ninguno) y liberación solo de lo marcado (nunca datos de usuario ni el juego). |
| **Paquetes .3106** | `Funciones/PaquetesView.swift` | Importación de `.3106`/`.3105`, inspección por el códec del motor, aplicación con backup+journal+SHA-256, restauración de originales y **confirmación cuando el juego cambió archivos parcheados**. |
| **Reemplazo de archivos** | `Funciones/…` + `Features/Files/FileReplaceView.swift` | Reemplaza/crea/borra un archivo de un contenedor con copia verificada, log persistente, restauración desde el log y presets. Ver `docs/REEMPLAZO-DE-ARCHIVOS.md`. |

El hub muestra el estado del motor (compatibilidad, backend, App Group, sesión de
parches, contenedores y paquetes importados) y avisa de que **las escrituras
solo ocurren con confirmación explícita** (ACTIVAR en Aim/Holo, Paquetes o
Reemplazo de archivos), siempre con preparación previa y copia de los originales.

## 2 · Motor: paridad 3.2.8 (build 0.4.5)

`Sources/Engine/` se ha completado con el endurecimiento que faltaba frente a
3106 3.2.8 (el C/ObjC ya era byte-idéntico):

- **`PatchEngine.swift`**: journal **schema 3** crash-safe
  (`prepared/applying/active/restoring/restored/rolledBack`), escritura del
  estado antes de tocar destinos, migración del journal viejo, rollback
  verificado, **restore fail-closed** con detección de destino modificado y
  snapshot de recuperación, recuperación automática al arrancar y borrado de
  directorios creados solo si quedan vacíos.
- **`SafeFileWriter.swift`** (nuevo): escritura in-place con `lstat`,
  `O_NOFOLLOW`, comprobación de identidad `st_dev/st_ino`, `ftruncate`, `fsync`
  y verificación SHA-256; destino nuevo con staging + `rename`.
- **`EngineTargetValidator.swift`** (nuevo): rechazo real de symlinks en
  ancestros y destino, y de destinos que no sean archivos regulares.
- **`SupportPolicy.swift`**: matriz **exacta** (26.0–26.6.1 `bad_query`;
  26.7–26.7.2 y 27.0–27.2 `worse_query`; 27.3 solo `24C5037i`; 17/18 sin kernel
  en la build pública), `verifiedRanges` derivado de la misma fuente y sonda con
  caché de 30 s.
- **`GrantRetry.swift`**: `withGrant` (grant → body → invalidar → re-grant →
  reintento único), mensajes por código `-1…-9/-254` y `invalidateWorseQueryCaches`.
- **`ExploitSupport.swift`**: invalidación de la caché C de worse_query y sonda
  real con `writable:true` para App Group y raíz de datos.

## 3 · Límites y decisiones

- **No se porta** la escritura de MobileGestalt/región/Siri AI, el modo
  supervisado, el teclado, el launch artwork ni la migración entre apps: exigen
  reinicio, pueden provocar bootloop/DFU y no aportan al público de Free Fire.
  La pestaña muestra esos datos en **solo lectura** y lo explica.
- El catálogo de contenedores muestra el nombre aproximado a partir del bundle ID
  (sin LaunchServices), por eso los apps conocidas tienen nombre amigable y el
  resto el identificador.
- Depende de la firma con **App Group** en iOS 26.7+/27.x, igual que el motor.
- El reemplazo manual no sustituye a los paquetes `.3106`: es soporte puntual.

## 4 · Verificación

- Validación estática: balance de delimitadores, imports, duplicados de tipos y
  referencias entre archivos (`jarvis-work/reports/verificacion/`).
- Compilación real: Codemagic (`codemagic.yaml`, workflow `ios-unsigned`).
- Comportamiento en dispositivo: solo verificable instalando la IPA firmada con
  ESign/GBox y un certificado con App Groups (iOS 26.7+/27.x).
