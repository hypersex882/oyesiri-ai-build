# CAMBIOS 0.8.0 (build 77) — 2026-12-01

**Tema:** preview 3D con la ropa REAL del juego.

## Qué cambia
- **Preview 3D del outfit real**: el Estudio sirve el catálogo 3D v4 con las prendas
  extraídas de los bundles del propio juego (top, bottom, zapatillas y casco del outfit
  actual) y un cuerpo en la *bind pose* de las prendas, con texturas difusas reales.
  Se refresca solo al abrir el preview (la app cachea por versión de catálogo/sha256).
- **Compatibilidad**: sin cambios de UI ni de login; mismo bundle
  `com.apple.mobile.MobileHouseArrest`.
- Versión `0.8.0` (build 77).

## Notas
- Si el servidor aún no tiene piezas para alguna prenda, el preview se muestra en modo
  parcial (chip PARCIAL) y el resto sigue visible.
- Instalación: IPA sin firmar; firmar con ESign/GBox en el iPhone.
