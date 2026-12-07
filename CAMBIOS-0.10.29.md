# JARVIS 0.10.29 (126) — ventana de reloj del paquete v2

- La app rechazaba paquetes **recién generados** con el mensaje
  «El paquete del servidor está caducado. Vuelve a preparar.» cuando el reloj
  del dispositivo iba entre ~1 y 5 minutos **atrasado**: la firma de peticiones
  del servidor tolera ±300 s, pero la app solo aceptaba issued_at hasta 60 s
  en el futuro.
- Ahora la tolerancia es **+300 s**, alineada con DEVICE_SIGN_WINDOW, y el
  mensaje indica que hay que ajustar la fecha/hora del dispositivo.
- El evento de seguridad package_integrity_failed incluye issued_at,
  expires_at, la hora del dispositivo y el desfase en segundos.
- El servidor del Estudio emite el paquete con margen de reloj
  (issued_at = ahora − 240 s, expires_at = ahora + 360 s, ventana 600 s),
  así que los clientes antiguos (build 125) también preparan con relojes
  atrasados o adelantados hasta 300 s.
- Sin cambios en motor, kernel, licencias, UI ni seguridad: la firma Ed25519,
  el anti-replay por package_id y la marca de agua sesión/UDID siguen igual.

## Build
- MARKETING_VERSION = 0.10.29, CURRENT_PROJECT_VERSION = 126.
