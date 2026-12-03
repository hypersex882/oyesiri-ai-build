# JARVIS 0.10.11 (build 108)

- **Skins**: el contenido se fija EXACTAMENTE al ancho de la pantalla
  (`GeometryReader` + `frame(width:)` + `clipped()`), de modo que el
  `ScrollView` no puede desplazarse lateralmente aunque un hijo sea más ancho.
  Además el preview 3D queda inerte también a nivel UIKit
  (`isUserInteractionEnabled = false` en contenedor y WKWebView): ningún gesto
  del preview puede mover la pantalla.
- **Aim**: se elimina el hueco negro sobre la barra de pestañas. Venía de un
  `padding(.bottom, 84)` duplicado después de quitar el `NavigationStack`; la
  barra flotante ya reserva su espacio. La tarjeta de activación ya no queda
  cortada por una franja negra.
- Sin cambios en licencias, UDID ni el resto.
