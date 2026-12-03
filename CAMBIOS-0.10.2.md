# JARVIS 0.10.2 (build 99)

Corrección de la preview 3D de Skins (el motor cargaba y no aparecía el
personaje de Alok para ver las prendas).

- **Arranque con tamaño real**: el `WKWebView` se crea con un marco inicial
  (360×460) y, cuando la tarjeta lo adjunta a la pantalla y le da su tamaño
  definitivo, `SkinWebEngine` lo detecta y fuerza un `resize` del motor. Antes
  la página podía inicializar el canvas 3D sin tamaño (o con el documento
  oculto) y quedarse sin animación aunque el motor estuviera listo.
- **Kick de layout**: tras estar listo se inyecta un script que fija el tamaño
  de `#viewport`/`.stage`, dispara `resize`/`visibilitychange` y vuelve a
  comprobar el canvas hasta 3 veces (el motor de la página redibuja con su
  `ResizeObserver`).
- **Comprobación real de dibujo**: se captura el canvas (`toDataURL`) y se
  comprueba que tiene tamaño y contenido; si sigue en blanco, se recarga la
  página automáticamente una vez.
- **Diagnóstico visible**: si la preview no dibuja, la pestaña Skins muestra una
  tarjeta con el detalle técnico (tamaño del canvas, si el documento está
  oculto, error JS) y un botón **Recargar preview**. La generación e inyección
  del skin sigue funcionando aunque la preview no dibuje.
- **Captura de errores JS**: se registra el primer error de la página para el
  diagnóstico.
- El resto (catálogo, generación e inyección) no cambia.
