# JARVIS 0.10.14 (build 111)

Activación incremental: el ritual completo (Holo en frío → Aim al 40% →
desactivar en el lobby) sin tener que reescribir todo el paquete.

## Activación incremental al 40%

- Con la sesión **ya ACTIVA** (por ejemplo solo Holo con FF cerrado), añadir
  el Aim en el 40% ya no exige DESACTIVAR ni re-preparar el Holo.
- **Preparar** solo descarga/compone el componente nuevo (Aim o Holo) sin
  tocar el journal; **ACTIVAR** lo añade con `appendActive`: escribe solo los
  destinos nuevos, verifica SHA-256 y mantiene el journal en `active`.
- El Holo ya aplicado **no se reescribe** (no se interrumpe lo que el juego
  ya leyó al arrancar).
- Cambios que siguen exigiendo DESACTIVAR: cambiar Aim ya activo, cambiar el
  arte/velocidad del Holo ya activo, o desactivar un componente.
- Si el añadido falla a medias, el motor revierte los destinos nuevos; si la
  reversión se verifica, el journal vuelve a la sesión anterior.

## Selección y UI

- El selector de Aim se desbloquea en sesión activa solo si aún no hay Aim;
  el de Holo solo si aún no hay Holo (con aviso: el Holo recién añadido solo
  pintará con FF cerrado).
- Guía AssistiveTouch: ritual por fases (1) Holo en frío con FF cerrado,
  (2) Aim al 40% con Activar parches, (3) desactivar en el lobby.
- Toasts: "Listo · pulsa ACTIVAR para añadir al 40%" y "Añadido al 40% ✓".

## Detalles técnicos

- `activeConfigKey` en el sobre cifrado: clave de lo escrito en el journal
  (puede diferir de la selección más nueva aún no aplicada). Compatibles con
  sobrescripciones anteriores (decode nil → `configKey`).
- Caché de paquetes del servidor con clave `delta:` para las adiciones: no
  reutiliza la caché de la configuración completa (evitaría re-añadir el
  Holo ya activo).
- Un fallo de preparación del delta **no** degrada la sesión a FAILED: se
  mantiene `.active` para poder reintentar o desactivar.
