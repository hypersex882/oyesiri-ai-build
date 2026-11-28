# OYE SIRI · Conexión con el servidor del Estudio

La app **no contiene parches ni claves del juego**. Todo se genera en el servidor
del Estudio y la app solo recibe el resultado de la operación. La licencia
`Hyp-...` se valida en tu panel **desde el servidor** (el secreto del panel nunca
viaja dentro de la app).

- Base de la API: `https://estudio.hypersexresellers.com`
- Panel de licencias: `https://hypersexresellers.com/panel`
- Cliente: `Sources/Core/Remote/` (APIClient, AuthService, RemoteControlService)

---

## 0. Licencia (sistema del panel)

Las claves `Hyp-...` (16 caracteres hexadecimales) se validan **directamente**
contra el worker de licencias del panel:

```
POST https://rx7licen.hypersexapp.workers.dev/validate
Content-Type: application/json

{ "key": "Hyp-XXXXXXXXXXXXXXXX", "udid": "<uuid/hex del dispositivo>" }
```
Respuesta válida (200):
```json
{
  "success": true,
  "key": "B8BAE4E8184C0978",
  "remaining": 2591999,
  "expires_at": 1790000000,
  "activated_at": 1780000000,
  "plan": "30 días",
  "days": 30,
  "duration_days": 30
}
```
Errores: 403 `revoked/expired/other_device/paused/share_detected/banned/maintenance/udid_required/udid_invalid/ipa_mismatch`,
404 `not_found`, 429 `rate_limited`.

La app muestra el mensaje correspondiente y **no guarda la clave**: guarda en
Keychain el plan, la caducidad y una máscara (`Hyp-••••••••C0978`).

> **Importante:** el worker liga cada clave al primer dispositivo que la valida.
> Si la clave ya se usó en otro equipo, aparece `other_device`; hay que
> desvincularla desde el panel o generar una clave nueva.

## 1. Sesión del Estudio (AIM / Holo)

#### 1.1 Obtener desafío
```
GET /api/challenge
```
```json
{ "ok": true, "challenge": "<hex>", "difficulty": 3, "expires_in": 300, "totp": false }
```

### 1.2 Resolver la prueba de trabajo (anti-bot)
La app calcula un `nonce` tal que:
```
sha256(challenge + ":" + nonce)  →  hex empieza por "000" (difficulty ceros)
```

### 1.3 Autenticar con la licencia (sesión del Estudio)
```
POST /api/auth
Content-Type: application/json

{ "code": "Hyp-XXXXXXXXXXXXXXXX", "challenge": "<hex>", "nonce": "<nonce>", "totp": "" }
```
Respuesta correcta (HTTP 200) + cookies `__Host-ipa_session` y `__Host-ipa_device`:
```json
{
  "ok": true,
  "csrf": "<csrf>",
  "role": "user",
  "owner": false,
  "name": "Cliente Estudio IPA",
  "license": { "plan": "Private External", "expires_at": 1790000000, "note": "..." },
  "expires_in": 604800,
  "session": "<id>"
}
```
La app guarda **solo** en Keychain: token de sesión, token de dispositivo, CSRF,
plan/máscara de licencia. **La clave nunca se guarda.** Esta sesión es necesaria
para las rutas `/api/aim/*` y `/api/holo/*`; si el servidor del Estudio no la
concede, la app entra igualmente con la licencia validada por el panel pero no
puede sincronizar AIM/Holo.

Errores manejados: `unauthorized`, `license_unavailable`, `banned`/`rate_limited`,
`device_locked`, `totp_required`, `studio_disabled`, `owner_maintenance`.

### 1.4 Sesión
- `GET /api/auth` con cookie de sesión → revalidar sesión.
- `POST /api/logout` con `x-csrf` → cerrar sesión y borrar Keychain.

---

## 2. AIM (selección de zona)

```
GET /api/aim/options           (cookie de sesión)
POST /api/generate/3105/aim    (cookie + x-csrf)
```
```json
{ "game": "ffth2026", "aim": "cabeza", "antenna": "sin", "name": "OYE SIRI", "label": "" }
```
El servidor devuelve el paquete generado (`filename`, `sha256`, `share`,
`download_url`). **La app no escribe ni guarda el paquete**: solo conserva
metadatos en memoria y el estado de la operación. La inyección en el juego se
hará por el túnel del dispositivo (AirLift) en la fase P1, consumiendo el paquete
en memoria y sin dejarlo en disco.

## 3. HOLO ARMA

```
GET  /api/holo/catalog          (cookie de sesión)
POST /api/holo/generate         (cookie + x-csrf)
```
```json
{ "game": "ffth2026", "art": "VERDE", "effect": "none", "color": "",
  "speed": 1.0, "intensity": 1.0, "name": "OYE SIRI" }
```
Igual que AIM: la app solo recibe metadatos y estado. No descarga ni persiste el
paquete `.3106`.

---

## 4. Requisitos del servidor

1. Servir los endpoints anteriores por **HTTPS** (el Worker proxy de Cloudflare
   inyecta `x-studio-proxy`, como ya está configurado).
2. Tener configurado el validador de licencias del panel
   (`ipa_license_url` + `ipa_license_secret` en `server.py`). La app nunca
   conoce ese secreto.
3. Devolver errores con JSON `{ "ok": false, "error": "<código>", "message": "..." }`.
4. Para que el túnel aplique sin rastro, el servidor debe entregar el paquete por
   una ruta de un solo uso y caducidad corta (la app no lo almacena).

## 5. Variables de la app

En `Sources/Core/Remote/RemoteConfig.swift`:
- `studioBase`, `panelBase` (ya apuntan a tus dominios).
- `pinnedSPKI`: lista de hashes SPKI SHA-256 (base64) para certificate pinning.
  Vacía = confianza TLS del sistema. Rellenar con los hashes de tu certificado
  (y un backup) para activar el pinning sin tocar el resto del código.
- Formato de clave: `^Hyp-[A-Za-z0-9]{8,32}$`.

## 6. Probar en dispositivo

1. Instala la IPA firmada.
2. Escribe una clave real `Hyp-...` del panel.
3. La app pide `/api/challenge`, resuelve el PoW, autentica en `/api/auth` y entra.
4. Cualquier error del servidor se muestra en el login con el mensaje devuelto.

---

## 7. Free Fire · perfil y outfit 3D (0.4.6)

Tras licencia+UDID, el login pide el **UID de Free Fire** y la región (sg, ind, r). La app envía:
POST /api/ff/link {uid, region} con la sesión del Estudio (cookie __Host-ipa_session, __Host-ipa_device,
x-csrf y firma de dispositivo, igual que las rutas AIM/Holo). Respuesta:
`json
{ ok: true, uid: 11807385, region: br, nickname: …, avatar_id: 102000015,
  clothes: [{id:204055013,type:bottom,name:null,image_url:/api/ff/image?itemID=204055013}],
  outfit_available: true, glb_url: https://estudio.hypersexresellers.com/api/ff/outfit.glb,
  glb_sha256: …, glb_size: 582464, demo: false }
`
- POST /api/ff/outfit (o GET /api/ff/outfit) devuelve la tarjeta con el descriptor del GLB.
- GET /api/ff/outfit.glb sirve el GLB **con la misma autenticación de sesión** (la app lo descarga con su
  cliente autenticado, no con URLSession anónima). Si no hay GLB para esa combinación:
  404 catalog_pending (la app cae al personaje actual).
- Errores: f_api_not_configured / f_unavailable → la app ofrece «Entrar sin outfit»; invalid_uid,
  uid_not_found, 
egion_invalid → bloquean el paso hasta corregir; 
ate_limited → reintento.
- La **API key** de Free Fire API Hub se configura solo en el servidor (FF_API_KEY o endpoint owner
  /api/admin/ff/config); la app nunca la recibe.
- **Modo demo** (FF_DEMO=1/config demo:true): sin key, el servidor devuelve perfil DEMO y un GLB real
  de demostración; la app lo marca con el chip DEMO.
- Detalle de arquitectura y roadmap del catálogo exacto: nalisis-afs-2026-11-28/11-PREVIEW-3D-OUTFIT.md.

