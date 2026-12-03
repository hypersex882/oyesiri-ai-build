# JARVIS 0.10.8 (build 105)

Corrección del gesto lateral (el 0.10.7 no lo eliminó del todo):

- **Skins / Aim / Holo / Config** ya **no van dentro de un NavigationStack**
  (no navegan a ninguna parte). Sin controlador de navegación no existe el
  gesto de "volver" que arrastraba toda la pantalla de lado a lado.
- **Dispositivo (Funciones)**: el bloqueo del gesto se refuerza con doble vía:
  - `isEnabled = false` a los recognizers de pop de borde y de contenido,
  - un `delegate` que devuelve `false` al intentar empezar el gesto (aunque
    SwiftUI lo reactive, no se inicia),
  - vigilancia continua y re-bloqueo al navegar/cambiar de pestaña,
  - recorre la ventana completa, no solo la vista del NavigationStack.

Resultado: en Skins las categorías siguen en varias filas fijas (0.10.7) y
ninguna pantalla se puede arrastrar lateralmente; se navega con los botones
«Atrás» explícitos.
