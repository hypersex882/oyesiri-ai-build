# JARVIS 0.10.25 (122) — build única con iOS 17/18

- La build (una sola IPA) pasa a incluir la **cadena kernel**: soporta
  **iOS 17.0–17.7.x** y **18.0–18.7.1** (kernel) y sigue soportando
  **iOS 26.0–26.6.1** (`bad_query`) y **26.6.2–27.2** (`worse_query`).
- En iOS 17/18 aparece la fila **KERNEL BLOQUEADO** en Aim: hay que pulsar
  **DESBLOQUEAR** una vez por lanzamiento (10–30 s; el iPhone puede congelarse
  un momento). El resto de flujos no cambia.
- iOS 18.7.2+ sigue sin acceso (Apple parcheó la cadena) y **A10 + iOS 17**
  sigue vetado.
- `project-kernel.yml` queda como variante histórica; la build normal ya es
  la build única.

## Build
- `MARKETING_VERSION = 0.10.25`, `CURRENT_PROJECT_VERSION = 122`.
- El workflow `build-unsigned-ipa.yml` genera la IPA sin firmar y verifica que
  la cadena kernel está incluida.
