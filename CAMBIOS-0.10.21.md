# CAMBIOS 0.10.21 (118)

## HOLO 3D · preview real del arma con tu holograma

- Nueva tarjeta **HOLO 3D** en la pestaña Aim: descarga del Estudio el
  modelo 3D real del arma (GLB extraido del juego: AK47, M4A1, SCAR,
  FAMAS, MP40, M1014, AWM), lo pinta en SceneKit y aplica el preview
  holografico con el arte/velocidad/intensidad actuales.
- Selector de arma (chips), rotacion automatica, cache con SHA-256
  verificado (`WeaponService`) y reutilizacion de `GLBSceneLoader`.
- Server: nuevos endpoints `GET /api/ff/weapons` y
  `GET /api/ff/weapons/<id>.glb`.
- Si no hay sesion del Estudio, la tarjeta queda inactiva sin romper Aim.
