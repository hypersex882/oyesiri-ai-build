# JARVIS 0.10.26 (123) — Funciones sin arrastre lateral

- **Funciones** (Config → Herramientas → Funciones) ya **no se presenta con
  `fullScreenCover`**: ahora es una **capa propia del shell**, igual que el
  resto de la navegación de JARVIS (sin `NavigationStack`). En iOS 27 la
  presentación de pantalla completa permitía arrastrar toda la pantalla en
  cualquier dirección; con una capa interna no existe ese gesto.
- **Dispositivo, Diagnóstico y Limpiador** añaden `.clipped()` extra para que el
  contenido no pueda desbordar en horizontal; el scroll sigue siendo solo
  vertical y la salida es el botón **«Atrás»**.
- Sin cambios en motor, licencias, red, kernel ni servidor.

## Build
- `MARKETING_VERSION = 0.10.26`, `CURRENT_PROJECT_VERSION = 123`.
