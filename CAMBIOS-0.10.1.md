# JARVIS 0.10.1 (build 98)

Corrección de la descarga del motor de Skins (el error «El archivo
index_xhr.html llegó incompleto»).

- **Causa raíz**: el CDN del motor (`update.warhypex.store`) actualizó
  `index_xhr.html` el 2 de diciembre de 2026 (quitó la etiqueta del beacon de
  Cloudflare): pasó de 230.654 a 230.287 bytes. La 0.10.0 validaba el tamaño
  exacto de la copia de referencia y rechazaba la versión nueva.
- **Búsqueda por contenido**: los 7 archivos se validan ahora por marcadores y
  rangos de tamaño (el HTML debe traer el motor, los JS sus APIs, el `.gz` su
  magic gzip, el pack su primera entrada), no por bytes exactos. Así una
  actualización menor del CDN ya no rompe la primera descarga.
- **Caché con manifest**: la caché guarda tamaño y SHA-256 reales de los 7
  archivos; si falta alguno o no coincide, se borra entera y se descarga el
  juego completo, sin mezclar versiones del motor.
- **Descarga más robusta**: `Accept-Encoding: identity` (evita que el CDN sirva
  Brotli y cambie los tamaños), comprobación de HTTP 200 (antes un 403 de
  Cloudflare se podía colar como archivo «incompleto»), reintento automático por
  archivo y mensajes de error más claros (HTTP rechazado / contenido no válido /
  conexión).
- El resto de Skins (preview, catálogo, generación e inyección) no cambia.
