# JARVIS 0.10.19 (build 116) — tabs nuevas y ciclo de Holo

Cambios de interfaz pedidos por el usuario.

## Tarjeta Holo: ciclo directo, sin configuración

- Tocar la tarjeta **cambia de holograma directamente**, sin abrir ninguna hoja
  de configuración.
- Secuencia por toque:
  `SIN HOLO → HOLO VERDE → HOLO FUEGO → HOLO CALAVERA → HOLO SANGRE → HOLO HALOWEN → SIN HOLO`.
- La **foto del holo se muestra completa, sin recortes** (ajustada al hueco con
  `scaledToFit`, fondo oscuro detrás), en un marco de 104 × 58 pt dentro de la
  tarjeta.
- Se elimina la hoja `HoloPickerSheet` y todo su código. Los valores de juego
  (`NORMAL/MÁX`), velocidad e intensidad se conservan de la configuración
  guardada; ya no se editan desde aquí.
- Sin botón de activación dentro de la tarjeta. El Holo se activa con el flujo
  normal: ATAJOS/voz (`Activar parches`) o `Abrir Free Fire` con los parches
  preparados.
- Se mantiene el estado (PREPARADO/ACTIVO/REINTENTAR) y los bloqueos por sesión
  activa/restauración forzada.

## Nuevo orden y contenido de pestañas

- **Aim · Estado · Skins · Funciones · Config**.
- **Estado** (`StatsView`) deja de estar dentro de Funciones y pasa a ser
  pestaña de primer nivel, con cabecera `FREE FIRE / Estado`.
- **Funciones** se queda con: Dispositivo, Diagnóstico, Probador y Limpiador.
  Se retira la tarjeta de Estadísticas del hub.

## Barra de pestañas mejorada

- Iconos a 20 pt, etiquetas a 10 pt, pestaña activa con fondo y borde de marca
  (`accentSoft` + borde rojo) e icono seleccionado relleno.
- Animación corta al cambiar (respeta Reducir movimiento), háptica de selección,
  sombra suave y material de la barra.
- Sigue siendo una barra flotante de 5 pestañas con objetivo táctil de 44 pt.

## Build

- Versión **0.10.19 (build 116)**.
- Sin cambios en motor, journal, seguridad, licencia ni endpoints.
- Compilación por GitHub Actions (IPA unsigned); firmar con ESign/GBox.
