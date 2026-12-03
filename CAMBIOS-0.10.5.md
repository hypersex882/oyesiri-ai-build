# JARVIS 0.10.5 (build 102)

Optimización y robustez del **motor de parches** (ACTIVAR/DESACTIVAR).

- **Journal v4**: cada registro guarda peso y mtime del original, peso del
  reemplazo y mtime real tras activar. Los journals v3 existentes siguen
  funcionando (se verifican con su fórmula y se operan en v4).
- **Paridad de pesos**: log tras preparar (`Paridad de pesos: X/Y iguales` con
  preview de deltas) y fila **PARIDAD** en Diagnóstico (informe y texto para
  compartir).
- **Más rápido, misma seguridad**: drift y clasificación de restauración se
  resuelven con un `stat` (peso + mtime) en vez de leer y hashear cada archivo;
  el pre-vuelo de copias comprueba existencia y peso, y el SHA-256 completo
  pasa a hacerse una sola vez al restaurar. La verificación SHA de cada
  escritura no cambia.
- **Escritura sin riesgo de SIGBUS**: si el reemplazo cambia de peso se escribe
  en staging y se sustituye con `rename` atómico (permisos copiados); ya no se
  hace `ftruncate` sobre el archivo vivo que el juego pueda tener mapeado.
- **Auto-reintento**: si el juego modifica un archivo entre preparar y
  activar, se re-prepara con el estado actual y se reintenta ACTIVAR una sola
  vez.
- **Transacciones huérfanas**: al arrancar se limpian carpetas de copias sin
  registro (crash entre crear la carpeta y publicar el journal) y se informa en
  el log.
- **Tiempos visibles**: `Activación aplicada en N ms` y `Restauración
  aplicada en N ms` en el log.
- **Ajustes del Holo**: velocidad e intensidad (0.5–2.0) en la pestaña Holo
  Arma; viajan en el payload del Estudio y en la clave de preparación (se
  re-prepara al soltar el control). Las sobrescripciones anteriores siguen
  siendo válidas.
- **Aim + Holo combinables**: mientras el paquete está PREPARADO ya no se
  bloquean las selecciones de la otra pestaña; añadir o cambiar la segunda
  opción invalida y re-prepara solo (el motor ya lo soportaba). La barra de
  activación muestra el resumen `AIM X + HOLO Y` y la preview de Holo añade
  el tag `AIM` (zona elegida o NINGUNO).
- **Bloqueos explicados**: los casos que antes cortaban en silencio (sin
  sesión del Estudio, ya ACTIVO, límite del servidor) muestran toast y log;
  al activar se recuerda que los parches se restauran al volver a JARVIS.
