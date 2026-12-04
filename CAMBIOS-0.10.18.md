# JARVIS 0.10.18 (build 115) — ajuste de Aim v2

Corrección del rediseño de Aim v2 según el brief definitivo del usuario.

## Zonas Aim: de vuelta dentro del preview

- Las 5 zonas (`CABEZA`, `CUELLO`, `PECHO`, `DRAG`, `BALAS MÁGICAS`) vuelven a
  estar **dentro del preview 3D**, con sus pills flotantes, sus líneas y el
  botón `ATAJOS`, exactamente como estaban antes del rail inferior.
- Se mantiene el resto de Aim v2: fondo de estudio neutro, iluminación con rim
  light, piso con sombra, borde y retículo en rojo de marca, badge de zona
  activa y encabezado `AIM · PRECISION`.
- Se mantiene el tamaño de preview al 56 % de la altura para que la tarjeta de
  Holo y la barra de activación quepan sin scroll agresivo.

## Tarjeta Holo: solo selector, sin botón de activación

- La mini-tarjeta de Holo conserva la **misma configuración** que la pantalla
  Holo Arma: `SIN HOLO` por defecto, las 5 fotos reales del arte, selector
  `NORMAL / MÁX`, velocidad e intensidad y estado del Estudio.
- **Cambia solo al tocarla**: el tap abre el selector y elegir un arte/ajuste
  actualiza la tarjeta (y prepara el paquete en el servidor).
- **Se elimina el botón `ACTIVAR HOLO`** de la tarjeta (y no hay botón de
  activación en el selector). El Holo se activa con el flujo normal de la app:
  Atajos/voz (`Activar parches`) o `Abrir Free Fire` con los parches preparados.
- Sin cambios en el motor, journal, claves de preparación ni seguridad.

## Build

- Versión **0.10.18 (build 115)**.
- Compilación por GitHub Actions (IPA unsigned); firmar con ESign/GBox.
