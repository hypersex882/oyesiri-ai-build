# JARVIS 0.10.10 (build 107)

Corrección del movimiento lateral que quedaba en Skins (el preview 3D del
motor consumía los arrastres y desplazaba el contenido):

- El preview del muñeco queda **inerte** (`allowsHitTesting = false`): los
  arrastres no los consume el WebView, así que Skins no se mueve ni de lado a
  lado. La página sigue desplazándose verticalmente con normalidad.
- Además, en el motor inyectado se añade:
  - CSS `touch-action: pan-y` y `overscroll-behavior: none` en html/body,
    viewport y canvas;
  - bloqueo JS de gestos horizontales (touch y pointer) y de `gesturestart`.
- Resultado: la vista 3D se sigue viendo, pero ya no gira ni arrastra el
  contenido al deslizar el dedo.
- Sin cambios en licencias Jrv-, UDID, Funciones ni el resto de pestañas.
