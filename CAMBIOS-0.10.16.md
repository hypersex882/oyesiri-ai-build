# JARVIS 0.10.16 (build 113)

Correcciones del ritual **Holo en frio -> Aim al 40% -> desactivar en el lobby**.

## El boton ACTIVAR HOLO ya no bloquea la seccion Aim

- La restauracion automatica al volver a JARVIS ya **no** se dispara cuando la
  sesion activa es SOLO Holo (ritual a medias). Antes, al volver a JARVIS en el
  40% para elegir y anadir el Aim, se lanzaba la restauracion del "lobby": el
  Aim quedaba bloqueado y el Holo se restauraba antes de tiempo.
- Al decidir si toca ANADIR AIM sobre un Holo ya activo, una clave de
  sesion antigua (sin velocidad/intensidad) ya no devuelve "incompatible": el
  boton **AIM · 40%** deja de quedarse deshabilitado sin explicacion. Un cambio
  real de ajustes del Holo sigue exigiendo desactivar.
- Si al recuperar la sesion desde el journal falta `activeConfigKey`, se
  recupera de la preparacion en memoria: el selector de Aim no se bloquea.

## DESACTIVAR con el atajo restaura SIEMPRE Aim y Holo

- Los Atajos/Siri/voz (DESACTIVAR) usan la restauracion normal y, si el juego
  cambio los archivos parcheados, **reintentan automaticamente en modo
  forzado**: los originales de Aim y Holo quedan restaurados con un solo toque.
- El toast y el log detallan que se restauro (por ejemplo «Aim + Holo VERDE») y
  cuantos archivos se devolvieron.
- Al volver a JARVIS, si una desactivacion anterior quedo a medias (journal
  vivo), se reintenta automaticamente (max. 1 vez/minuto) para no dejar un
  componente restaurado y el otro parcheado.
- La restauracion automatica del lobby tambien fuerza si hace falta: nunca
  queda Aim restaurado y Holo parcheado (ni al reves).
- El boton DESACTIVAR de la app mantiene la confirmacion de «Forzar
  desactivacion» (no fuerza sin preguntar).

## Guia

- AssistiveTouch: el paso «Desactivar parches» explica que restaura los
  originales de Aim y Holo y que el atajo fuerza la restauracion si hace falta.
