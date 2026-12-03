# JARVIS 0.10.3 (build 100)

Corrección de la preview 3D (la pantalla de bienvenida del motor tapaba a Alok).

- **Causa**: el motor web de la página pinta una pantalla de bienvenida
  (`#welcome-overlay`, z-index 9999) delante del canvas 3D hasta que se pulsa
  «Vào Web Mod». La app intentaba ocultarla inyectando la CSS después de cargar,
  pero en el iPhone ese ocultado no llegaba a aplicarse (el overlay se quedaba
  encima y no se veía el personaje; el motor sí estaba dibujando debajo).
- **CSS al inicio del documento**: ahora la CSS que oculta la bienvenida y la UI
  de la página se inyecta como `WKUserScript` en `documentStart`, antes de que
  la página se pinte, así que el splash nunca llega a mostrarse.
- **Dismiss explícito**: tras cargar y durante la preparación se pulsa
  `#welcome-enter`, se marca `sessionStorage` como visto y se **elimina del DOM**
  cualquier overlay/diálogo que tape el canvas (idempotente, varias veces).
- **Reinyección**: se refuerza en `didFinish`, en cada intento de preparación y
  en cada kick de layout/recarga.
- **Diagnóstico**: el chequeo del canvas incluye ahora si queda algún overlay
  visible (`overlay=true/false`) y el umbral de “canvas dibujado” baja a 5.000 B
  (una preview real en tarjeta pequeña puede pesar ~16 KB).
- El resto (descarga, catálogo, generación e inyección) no cambia.
