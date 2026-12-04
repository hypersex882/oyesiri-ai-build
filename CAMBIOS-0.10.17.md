# JARVIS 0.10.17 (build 114) — AIM v2

Rediseño de la pantalla **Aim** y eliminación de la pestaña **Holo Arma**: todo
el Holo se elige y se activa desde la propia pantalla de partida.

## Preview 3D al 100 % (nuevo estudio)

- **Fondo neutro de estudio** en lugar del degradado verde/rojo: base grafito,
  foco cenital, viñeta y un filo rojo de marca. El personaje (outfit real) es
  ahora lo único saturado del cuadro y resalta mucho más.
- **Iluminación rehecha**: key frontal con sombra suave, fill de relleno, **rim
  frío** que recorta hombros/pelo y foco cálido bajo que ancla la figura.
- **Piso de estudio** con sombra de contacto y anillo de marca: el personaje deja
  de levitar sobre la nada.
- **Partículas reducidas** a motas tenues + un único barrido fino en color de
  marca; se apagan con **Reducir movimiento** (igual que la levitación y el
  pulso del retículo).
- Retículo, fogonazo y anillos de disparo pasan al **rojo de marca** (el verde
  queda solo en `LIVE`/estados). El borde voltáico verde del preview se
  sustituye por borde glass + filo rojo.
- Se retira el badge «ENTERPRISE» (el eyebrow de la cabecera pasa a
  `AIM · PRECISION`); arriba a la derecha se muestra la zona activa
  (`SIN AIM`, `CABEZA`, ...) y su estado.

## Zonas Aim: botones y líneas

- Las 5 pills flotantes sobre el cuerpo se sustituyen por un **rail horizontal
  de zonas** debajo del preview: 5 botones + `SIN AIM`, todos de **44 pt** de
  alto, con selección clara y sin tapar al personaje.
- Dentro del 3D queda **solo la zona seleccionada**: su etiqueta, la línea
  curva y el retículo. Tocar la etiqueta deselecciona.
- El botón «ATAJOS» deja de flotar sobre el cuerpo: pasa a una fila fija junto
  a la mini-tarjeta de Holo.
- El preview baja a ~52 % de la altura para dejar sitio al rail y a la tarjeta
  (el contenido sigue siendo scrollable).

## Mini-tarjeta Holo (sustituye a la pestaña)

- **Por defecto: `SIN HOLO · Añade un holograma al Aim`** (borde discontinuo).
  Al tocarla se abre la hoja **HOLO ARMA** con las **5 fotos reales** de los
  artes (`art-verde`, `art-fuego`, `art-calavera`, `art-sangre`, `art-halowen`),
  la opción `SIN HOLO`, el selector `NORMAL / MÁX`, los ajustes de
  velocidad/intensidad y el estado del Estudio.
- Con un Holo elegido, la tarjeta muestra miniatura + arte + juego + ajustes y
  un botón compacto **ACTIVAR HOLO** que conserva el ritual en frío (un solo
  toque, sin cambiar el motor ni las claves de paquete).
- La tarjeta respeta los bloqueos existentes: con parches activos sin poder
  añadir Holo, o con restauración forzada pendiente, muestra candado y motivo.
- Persistencia, preparación y sincronización del Estudio son las mismas de
  antes (`selectedHoloArt`, `selectedHoloGame`, `holoEnabled`, `holoSpeed`,
  `holoIntensity`, `scheduleActivationPrepare`); **no cambia ningún contrato**
  con el motor.

## Tab bar de 4 pestañas

- `Aim · Funciones · Skins · Config`. La pestaña «Holo Arma» desaparece.
- `HoloArmView.swift` se elimina; los modelos del Holo (`HoloArt`, `HoloGame`,
  assets y `HoloArtImage`) se mueven a `Features/Holo/HoloModels.swift`.
- Textos de ayuda actualizados: el Holo se activa desde su mini-tarjeta en Aim.

## Build

- Versión **0.10.17 (build 114)**.
- Sin cambios en: motor de parches, journal, seguridad, licencia/sesión,
  endpoints ni claves de preparación.
- Compilación por GitHub Actions (IPA unsigned); firmar con ESign/GBox como
  siempre.
