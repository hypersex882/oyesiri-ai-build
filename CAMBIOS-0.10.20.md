# JARVIS 0.10.20 (build 117) — sistema de activación profesional

Rediseño de la consola de activación y del feedback al preparar la selección.

## Nueva consola de activación

- **Cabecera de estado**: icono, título y descripción del estado del motor, más
  el **tiempo real** de la operación en curso (solo mientras prepara/activa/
  desactiva) y un acceso directo **REGISTRO** que abre la hoja de logs reales.
- **Componentes preparados**: dos chips (AIM · zona / HOLO · arte + servidor)
  con su fase (`SIN ELEGIR`, `ELEGIDO`, `PREPARANDO`, `LISTO`, `ACTIVO`, `ERROR`)
  y color semántico, para ver de un vistazo qué se va a escribir.
- **Progreso honesto**: durante `PREPARANDO`, `ACTIVANDO` y `DESACTIVANDO` se
  muestra una barra animada (sin inventar porcentaje), el detalle de lo que está
  haciendo el motor y el tiempo transcurrido. Respeta «Reducir movimiento».
- **Guía del ritual**: tira de 4 pasos — Elegir · Preparar · Activar ·
  Desactivar — con el paso actual resaltado.
- **Última acción**: línea con el último registro real del motor (texto + hora).
- **Háptica de estado**: éxito al quedar LISTO/ACTIVO, error en fallo, impacto
  suave al empezar una operación.
- Botones primario (AIM · 40 %), DESACTIVAR y VOZ con la misma acción y
  semántica que antes; se mantienen forzar desactivación, descartar, kernel y
  «Restaurar al volver a JARVIS».

## Sin cambios funcionales

- Mismas llamadas (`activateAimAt40`, `deactivatePatches`, `discardPreparation`,
  `forceDeactivatePatches`, `unlockKernel`), mismas claves de paquete y journal.
- La selección de Aim/Holo sigue preparando automáticamente el paquete; ahora el
  usuario ve el estado real de esa preparación.

## Build

- Versión **0.10.20 (build 117)**.
- Compilación por GitHub Actions (IPA unsigned); firmar con ESign/GBox.
