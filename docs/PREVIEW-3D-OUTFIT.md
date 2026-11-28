# Preview 3D con la ropa equipada del jugador (0.4.6)

La pestaña **Aim** puede mostrar el outfit de la cuenta de Free Fire vinculada al dispositivo. El login
pide el UID de Free Fire después de licencia + UDID; la app consulta al Estudio y renderiza un **GLB**
descargado y cacheado con SceneKit. Si el outfit 3D no está disponible, se muestra el personaje actual
y un chip de estado (nunca una pantalla vacía).

## 1 · Flujo de usuario

1. Login: **LICENCIA → UDID → UID FF** (5–15 dígitos + región SG/IND/BR).
   - UID inválido/no encontrado/región incorrecta: error y reintento (no entra).
   - Servidor FF no configurado o degradado (sin API key, proveedor caído, cuota): aparece
     **«Entrar sin outfit»** y la app entra igualmente; en Aim queda el chip **VINCULAR UID**.
2. Aim: el chip indica el estado: `VINCULAR UID` · `OUTFIT…` (descargando) · `OUTFIT·nickname` (listo) ·
   `SIN OUTFIT` (error con reintento) · `DEMO` (modo demostración sin API key).
3. La identidad FF se guarda en **Keychain** y se restaura al abrir la app; al cerrar sesión se borra
   junto con la caché de outfits.

## 2 · Qué hace la app

- **OutfitService**: `POST /api/ff/outfit` con la sesión del Estudio → tarjeta del outfit
  (`nickname`, `avatar_id`, `clothes[]` con tipo/imagen, `glb_url`, `glb_sha256`, `glb_size`).
- **Descarga autenticada** del GLB (cookies de sesión + firma de dispositivo), límite **20 MB**,
  verificación **SHA-256** y 1 reintento.
- **Caché** en `Application Support/JARVIS/OutfitCache/` (LRU 6 outfits / 120 MB, protegida y excluida
  de backup); clave = avatarId+clothes+catalog_version (sin UID).
- **GLBSceneLoader**: lector glTF 2.0 binario propio para SceneKit (mallas, materiales, texturas
  PNG/JPEG embebidas, nodos con matrix/TRS, alpha BLEND/MASK; sin skins/animaciones).
- **AimPreview3DView**: el nodo GLB se inyecta en el pivote del personaje; la mira, anclas de zonas,
  partículas y animación de disparo se mantienen. Fallback: el personaje actual (OBJ/procedural).

## 3 · Servidor (Estudio)

| Ruta | Uso |
|---|---|
| `POST /api/ff/link` | Vincula UID+región a la sesión/dispositivo (guarda perfil y prendas) |
| `POST /api/ff/outfit` · `GET /api/ff/outfit` | Tarjeta del outfit + descriptor del GLB |
| `GET /api/ff/image?itemID=` | Icono de una prenda (proxy con caché) |
| `GET /api/ff/outfit.glb` | GLB del outfit (caché en disco; `404 catalog_pending` si no existe) |
| `GET/POST /api/admin/ff/*` | Estado, config de API key/región/demo, purga de caché, catálogo, probe |

La **API key de Free Fire API Hub** se configura solo en el servidor:
`FF_API_KEY` (entorno) o `POST /api/admin/ff/config` como owner (`{api_key, region}`); nunca viaja en la
app. Sin key, los endpoints responden `ff_api_not_configured` y la app usa la salida sin outfit.

**Modo demo** (`FF_DEMO=1` o config `demo: true`): sin key, el servidor sirve un perfil `DEMO` y un GLB
**real** de demostración (`state/ff-outfit/demo.glb`, mallas del juego del usuario). Sirve para validar
todo el flujo; la app muestra el chip `DEMO`. Se desactiva al configurar la key.

## 4 · Catálogo 3D (siguiente fase)

El GLB demo usa 3 piezas reales del juego (falda/pelo/zapatos) y un esqueleto base. Para el outfit
**exacto** de cualquier UID hay que resolver el CDN de bundles por ítem y el ensamblador UMA completo
(ver `analisis-afs-2026-11-28/11-PREVIEW-3D-OUTFIT.md` §6 y el informe de extracción). Hasta entonces:
con API key, el servidor devuelve el outfit real (nickname + IDs + iconos) y el GLB demo si el pipeline
de catálogo no tiene esa combinación.

## 5 · Límites / avisos

- Requiere iOS 17+; sin App Group el motor de parches no funciona, pero el outfit 3D es independiente.
- Datos de cuenta vía API no oficial de Free Fire; uso bajo responsabilidad del usuario y términos de
  Garena. El UID se usa solo para consultar el perfil y no se registra en claro en la auditoría.
- Si el servidor no responde, la app funciona y reintenta; el login nunca se bloquea por el paso FF
  cuando el proveedor está caído.
