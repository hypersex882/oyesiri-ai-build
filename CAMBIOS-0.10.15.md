# JARVIS 0.10.15 (build 112)

Botones de activación por componente: HOLO y AIM · 40% por separado, un
solo toque cada uno (sin PREPARAR → AÑADIR).

## Botón HOLO (pantalla Holo Arma)

- **ACTIVAR HOLO**: prepara y activa SOLO el holograma, aunque en Aim tengas
  un Aim elegido. Con Free Fire cerrado el Holo pinta al entrar.
- Si la sesión ya está activa sin Holo, el mismo botón prepara el delta (si
  falta) y lo añade al 40% en un gesto.
- Si el Holo ya está ACTIVO, el botón lo indica y ofrece reaplicar.

## Botón AIM · 40% (barra de Aim)

- **AIM · 40%**: un solo toque. Inactivo → prepara y activa SOLO el Aim
  (clave `aim|none`). Activo sin Aim → prepara el delta y lo añade.
- Sustituye al antiguo par PREPARAR → ACTIVAR de la barra; DESACTIVAR y el
  micrófono se mantienen.
- Estados en el botón: AIM · 40% / ACTIVAR AIM / AÑADIR AIM / AIM ACTIVO /
  PREPARANDO… / REINTENTAR.

## Ritual recomendado

1. FF cerrado → **HOLO** en su pantalla (pinta al entrar).
2. En el 40% → **AIM · 40%** (añade solo el Aim).
3. Lobby → **DESACTIVAR**.

## Detalles técnicos

- `pendingComponentActivate` (`.holoOnly` / `.aimOnly`): la preparación por
  componente pide solo ese paquete al servidor y fija
  `expectedPrepareKey` a la clave del componente (no a la selección completa
  de la UI).
- `autoActivateAfterPrepare` / `autoAppendAfterPrepare`: tras preparar, el
  motor activa o hace `appendActive` sin un segundo toque.
- El sobre cifrado escribe `aimRaw`/`holoEnabled` desde la clave del paquete
  (no desde la UI) para que el restore cuadre con `configKey`.
- `scheduleActivationPrepare` no invalida una activación por componente en
  curso (debounce de la UI).
- Guías de fallo limpian `pendingComponentActivate` y los flags de auto.