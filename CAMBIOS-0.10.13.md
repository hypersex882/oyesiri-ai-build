# JARVIS 0.10.13 (build 110)

El Holo se lee al arrancar Free Fire (antes del 40%) y el Aim después; este
release acomoda el ritual para que ambos apliquen siempre.

## Atajo "Abrir Free Fire" con activación previa (Fase A)

- El atajo **Abrir Free Fire** ahora activa los parches preparados **antes** de
  lanzar el juego y lo abre en cuanto la escritura termina. Así el Holo se
  escribe con Free Fire cerrado (el juego lee los shaders al arrancar, antes
  del 40%).
- Si la activación no puede arrancar (licencia, kernel, selección…), el juego
  se abre igualmente: el motivo queda visible en pantalla y en el log.
- Si JARVIS no está en ejecución, el atajo abre el juego directamente (como
  hasta ahora) sin dejar comandos pendientes.
- Si la preparación sigue en vuelo al disparar el atajo (selección reciente o
  vuelta desde DESACTIVAR), se espera —forzando sin debounce, hasta 30 s— y
  se activa antes de abrir: abrir sin escribir dejaría el Holo inerte y solo
  aplicaría el Aim (leído tras el 40%).
- **Cierra Free Fire por completo antes del atajo**: si el juego queda en
  segundo plano no vuelve a leer los shaders y el Holo no colorea.

## Reaplicar al 40% con sesión ya activa (Fase B)

- Con la sesión **ya ACTIVA**, pulsar **Activar parches** (atajo o voz) ya no
  se ignora: reescribe los destinos con el mismo estándar de verificación que
  la activación (SHA-256 en memoria contra el journal, peso por archivo y
  SHA-256 final de cada destino), sin tocar los originales respaldados.
- El journal sigue en `active`; si algo falla a medias, los backups permiten
  DESACTIVAR y se puede reintentar.
- El paquete cifrado **ya no se borra al activar**: si iOS mata JARVIS, al
  volver se recupera la sesión activa lista para reaplicar o desactivar.

## Guía y mensajes (Fase C)

- Guía AssistiveTouch actualizada: "Abrir Free Fire" explica que activa antes
  de abrir, y "Activar parches" indica el refuerzo al 40% (el Holo ya se
  aplicó al abrir).
- Toast "Reaplicado al 40% ✓" al confirmar la reescritura.

## Diagnóstico

- La nota "worse_query no devolvió el mapa de contenedores" solo aparece en
  iOS 27.2+ (donde ese mapa es obligatorio). En iOS 26.x un mapa con 0 es
  normal: MCM resuelve los contenedores sin él. En su lugar se muestra
  "Acceso correcto. En este iOS el mapa de contenedores no aplica".
