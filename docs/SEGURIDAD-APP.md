# OYE SIRI · Seguridad de la app

Objetivo: que la app **no contenga parches** y que una copia crackeada no
encuentre lógica sensible dentro del binario. Todo lo valioso vive en el servidor.

## 1. Qué NO está en la IPA

- No hay paquetes `.3106`/`.3105` ni parches del juego.
- No hay claves privadas, secretos del panel ni tokens de administrador.
- No hay claves de licencia guardadas en claro.
- No se descarga ni se escribe en disco ningún parche: los paquetes se piden al
  servidor para cada acción y solo se mantienen en memoria durante la operación.

## 2. Autenticación y sesión

- Login con `GET /api/challenge` → PoW SHA-256 (`0` * difficulty) → `POST /api/auth`.
- La licencia `Hyp-...` se valida **en el servidor** contra el panel. El secreto
  del panel nunca viaja en la app.
- Tokens de sesión/dispositivo/CSRF guardados en **Keychain**
  (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), **nunca** en UserDefaults.
- `URLSessionConfiguration.ephemeral`: sin caché HTTP, sin cookies persistentes;
  las cookies de sesión se leen de la respuesta y se envían manualmente.
- Cierre de sesión: `POST /api/logout` + borrado de Keychain.
- Sesión atada al dispositivo en el servidor (cookie `__Host-ipa_device`).

## 3. Transporte

- **HTTPS obligatorio** para todos los endpoints (ATS activo, sin excepciones).
- **Certificate pinning (SPKI SHA-256)** implementado en `APIClient`.
  Activar rellenando `RemoteConfig.pinnedSPKI` con el hash base64 del SPKI de tu
  certificado y un pin de respaldo. Sin pines, se usa la confianza TLS del sistema.
- Cabeceras `Origin`/`Referer` del Estudio y `User-Agent` propio de la app.
- Timeouts acotados y `waitsForConnectivity = false`.

## 4. Entorno

- `SecurityGuard` detecta **jailbreak** (rutas/escritura fuera del sandbox,
  `DYLD_INSERT_LIBRARIES`) y **depurador adjunto** (build Release).
- En un dispositivo comprometido el login muestra un aviso y **bloquea la
  validación** (no hay atajo local).
- La app no registra en logs la clave, tokens ni el contenido de los parches.

## 5. Recomendaciones del servidor (para blindaje completo)

1. Mantener la validación de licencia en el panel (como ya hace `server.py`).
2. Rate-limit por IP/sesión (ya existe) y bloqueo por intentos fallidos (ya existe).
3. Un código = un dispositivo (ya existe con binding de dispositivo).
4. Entregar los paquetes generados por **URL de un solo uso con caducidad corta**
   y borrarlos tras la descarga.
5. Revocación desde el panel: al revocar una licencia, la siguiente revalidación
   invalida la sesión y la app vuelve al login.
6. Cloudflare Worker: no exponer el origen fuera del proxy (`x-studio-proxy`).

## 6. Limitación honesta

El servidor no puede escribir en el juego de otro dispositivo por sí solo: la
inyección real usa el túnel/AirLift del dispositivo (P1). Por eso esta versión
solicita los paquetes al servidor y **no** los guarda; cuando se conecte el
túnel, el paquete se consumirá en memoria y se destruirá al terminar.

## 7. Buenas prácticas para distribuir

- Firmar la IPA con un certificado propio de empresa/desarrollador.
- No publicar builds de depuración (`DEBUG`) ni con el pinning desactivado.
- Rellenar `pinnedSPKI` antes de la release final.
- No incluir la clave de licencia de ningún cliente en el repositorio.
