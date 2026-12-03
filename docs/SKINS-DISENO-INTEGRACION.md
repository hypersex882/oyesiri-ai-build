# Diseño de integración de Skins en JARVIS — 0.10.0 (build 97)

Documento de diseño (task-3). Implementación: task-4. Fuentes técnicas:
`skins-reference/ENGINE-FILES.md`, `skins-reference/NATIVE-JS-BINARIO.md`,
`skins-reference/files.json`, `lead-work/exports/` (catálogo y exports reales
verificados ejecutando el motor en Chromium) y el código actual del repo.
Los specs `REF-WEB-SPEC.md`/`REF-BINARY-SPEC.md` de los analistas se
reconciliarán al llegar; el diseño aísla esos detalles en pocos tipos
(`SkinAssets`, `SkinLocalServer`, `SkinWebEngine`) para que un cambio de detalle
no afecte a la UI ni a la inyección.

## 0. Resumen y alcance

Sustituir el placeholder «PRÓXIMAMENTE» de la pestaña **Skins** por el estudio
real de la app de referencia: preview 3D del personaje (motor web three.js de
EasyCheats dentro de un `WKWebView` servido por un HTTP local), catálogo real de
228 ítems por categorías, y botón **GENERAR/INYECTAR SKIN** que ejecuta el
export del motor y escribe el bundle resultante en el contenedor de Free Fire.

Decisiones de alcance:

- **MVP (sí):** descarga/caché de archivos del motor, servidor local, preview,
  selección sincronizada, generación (export), inyección en contenedor FF
  NORMAL/MAX con backup/validación, catálogo real, UI, versión 0.10.0 (97),
  documentación.
- **MVP (no):** galería de texturas (queda preparada y documentada), descarga de
  `skinassets.pack` (26 MB, opcional; se puede activar con una bandera),
  restore guiado de la última inyección (se guarda el registro para una
  próxima build).

No se empaqueta ningún asset grande en el IPA: todo se descarga en runtime
(≈ 63,5 MB obligatorios desde la revisión final: el `skinassets.pack` con las
   texturas de la preview 3D pasó de opcional a necesario).

## 1. Mapa del código actual que se reutiliza

### 1.1 Skins (lo que hay hoy)

| Ruta | Estado | Uso nuevo |
|---|---|---|
| `Sources/Features/Skins/SkinsView.swift` | placeholder «PRÓXIMAMENTE» (líneas 3-29) | **se sustituye** por el estudio real |
| `Sources/Features/Skins/SkinCatalog.swift` | 214 opciones con nombres en español, `SkinCatalog`/`SkinOption`/`SkinCategory` + `SkinSelectionStore` (líneas 4-275) | **se mantiene como capa de etiquetas** por `id` (fallback: nombre del motor); store v2 con índices globales |
| `Sources/Features/Skins/SkinCharacterPreview.swift` | preview SceneKit propio (`SkinModelKind.rouk/.sakura`) | **queda sin uso** (el preview real es el WKWebView). Se incluye igualmente para no tocar `CharacterModelLoader`; es código muerto pequeño |
| `Sources/Features/Skins/SkinTexture.swift` | 4 texturas (2 con `targetFileName`) | opcional; se actualiza `targetFileName` a los valores de `files.json` y se usa la infraestructura de inyección |
| `Sources/Features/Skins/SkinSelectionExporter.swift` | manifiesto JSON de selección (sin inyección real) | **sin uso**; se conserva (documentado como legado) |
| `project.yml` líneas 53-60 | exclusiones de los 4 `.swift` de Skins | **se eliminan** todas las exclusiones de `Features/Skins/*` |

`SkinsView` se engancha en `AppShell` (rama `.skins`, líneas 51-55) y `AppTab`
(línea 8, icono `tshirt` líneas 28-38): no hay que tocar navegación.

### 1.2 Design system (obligatorio para mantener el estilo P0)

- `Sources/DesignSystem/Tokens.swift`: `Tokens.bg/surface/accent/…`,
  `Typography.*`, radios y `Tokens.screenPadding`.
- `Sources/DesignSystem/Backgrounds.swift`: `AppBackground` (fondo global).
- `Sources/DesignSystem/Components/`: `ScreenHeader`, `GlassCard`,
  `SectionLabel`, `PrimaryButton`, `SecondaryButton`, `ProgressBar`,
  `StatusPill`, `WarningBanner`, `EmptyState`, `SheetShell`.
- `Sources/Core/Formatting.swift`: `Formatting.bytes/percent/dataSize`.
- `Sources/Features/Aim/…` y `HoloArmView.swift` sirven de patrón de tarjeta
  (hero + overlays) y de estados (LISTO/ACTIVO, toasts, logs).

### 1.3 Estado y flujos de la app

- `Sources/App/AppState.swift`: `remoteSession` (29), `isLoggedIn` (15),
  `isDemoSession` (16), `activationState` (35), `containers` (161),
  `showToast(_:style:)` (446), `appendLog(_:kind:)` (461),
  `enforceSecurityGate(action:countsAttempt:)` (2318), ACTIVAR/DESACTIVAR
  (1747/2013) y guardas de iOS (`engineUnavailableMessage`, 2188). Los flujos
  reales de parches usan `SandboxPatchEngine`, no `AppState+Flows` (274 líneas,
  que son la demo P0).
- `Sources/Core/AppVersion.swift`: versión/build leídos del bundle (5-19); no
  hay que tocar texto.
- `Sources/App/Preferences.swift`: patrón de persistencia con `@AppStorage`.

### 1.4 Motor del dispositivo (lo que se reutiliza para inyectar)

| Componente | Ruta / líneas | Uso |
|---|---|---|
| `ContainerResolver.resolve(bundleID:)` | `Engine/ContainerResolver.swift:12-107` | resolver contenedor FF normal/MAX (MCM → worse_query → metadata) |
| `SafeFileWriter.write(_:to:)` / `sha256File` | `Engine/SafeFileWriter.swift:27, 51` | escritura verificada (usa `FileReplaceService`, no se llama directo) |
| `FileReplaceService.replace(targetPath:payload:bundleID:appName:backupRequested:)` | `Engine/FileReplace/FileReplaceService.swift:400-498` | **vía principal de inyección**: valida rutas protegidas/containment/symlinks, copia y verifica backup, escribe con `SafeFileWriter`, relee SHA-256 y registra la operación |
| `FileReplaceService.restore(record:)` | idem:585 | base para un futuro «restaurar skin» (los `FileReplaceRecord` se guardan) |
| `FileReplaceError` / `PatchEngineError` | idem:80-119 / `Engine/PatchEngine.swift:68-186` | mensajes en español ya listos |
| `EngineTargetValidator.validateFileTarget` | `Engine/EngineTargetValidator.swift:59-91` | validación adicional de ancestros si hiciera falta |
| `GrantRetry.withGrant/failureMessage` | `Engine/GrantRetry.swift:22-178` | ya usado dentro de `FileReplaceService`; códigos de grant → mensajes |
| `SupportPolicy.backendKind/rejectionReason/probeCached` | `Engine/SupportPolicy.swift:166, 244, 316` | gate iOS 17/18/26/27 y mensaje claro de «sin acceso al contenedor» (sustituye al túnel del original) |
| `SandboxPatchEngine` | `Engine/PatchEngine.swift:188+` | **no se usa** para skins: el journal es para parches con paquetes del servidor; mezclar ambos complicaría restore. Se reutiliza su infraestructura (SafeFileWriter/GrantRetry), no su journal |

### 1.5 Red y hosting (lo que se reutiliza para descargar)

- `Sources/Core/ObfuscatedValues.swift`: `Obfuscated.string("base64…")` acepta
  base64 simple; las 6/7 URLs del motor se guardan en base64 (no aparecen en
  `strings` como texto claro) sin tocar la clave AES-GCM.
- `APIClient` (`Core/Remote/APIClient.swift:48-73`) es para el servidor del
  Estudio (allowlist + pinning + cookies): **no sirve** para
  `update.warhypex.store`; `SkinAssets` usa su propio `URLSession` efímero sin
  pinning (host externo del dueño del proyecto), con timeout largo (60 s por
  recurso) y `Cache-Control: no-store`.
- `ShareServer` (`Sources/Funciones/ShareServer.swift`) es la referencia de
  `NWListener` ya usada en la app: mismo patrón de `NWListener` + parseo HTTP
  manual, pero `SkinLocalServer` escucha **solo en 127.0.0.1** y sirve el
  directorio del motor sin PIN.

## 2. Motor original verificado (contrato a replicar)

### 2.1 Archivos (URL → nombre local → ruta que pide la página)

| # | URL (`https://update.warhypex.store/d/…`) | Archivo local | Bytes | Content-Type |
|---|---|---|---|---|
| 1 | `/14767297` | `index_xhr.html` | 230.654 | `text/html; charset=utf-8` |
| 2 | `/7a0b37a2` | `wardrobe-app.js` | 14.873 | `text/javascript; charset=utf-8` |
| 3 | `/dd34e07e` | `wardrobe-preview.js` | 528.208 | `text/javascript; charset=utf-8` |
| 4 | `/f7d33f34` | `wardrobe-b6178fca57b6.gz` | 5.789.396 | `application/gzip` |
| 5 | `/84f09486` | `export-f5626d75adfe-0.bin` | 16.000.000 | `application/octet-stream` |
| 6 | `/29ce9d81` | `export-f5626d75adfe-1.bin` | 14.708.227 | `application/octet-stream` |
| 7 (op.) | `/7e970267` | `skinassets.pack` | 26.211.832 | `application/octet-stream` |

- Los `export-*.bin` forman **un solo gzip de 30.708.227 B**; se sirven tal cual
  y la página los pide por XHR y los descomprime (no se concatenan en Swift).
- `skinassets.pack` solo contiene 283 imágenes de UI (`[u32 len][nombre][u32
  tamaño][datos]…`); el MVP lo sirve como **404** en `/assets/**` (la página sigue
  funcionando) y deja la descarga opcional tras una bandera.
- La página se auto-arranca: `index_xhr.html` pide
  `./wardrobe-b6178fca57b6.gz`, `./wardrobe-app.js` y `./wardrobe-preview.js`
  con URLs **relativas**; por eso se sirven en la raíz con esos nombres.

### 2.2 Servidor local (SkinFileServer original)

- `NWListener` TCP en `127.0.0.1`, puerto efímero (`http://127.0.0.1:<puerto>`).
- Respuesta: `HTTP/1.1 200 OK` + `Content-Type` por extensión + `Content-Length`
  + `Access-Control-Allow-Origin: *` + `Cache-Control: no-store`.
- Rutas: `/index_xhr.html`, `/wardrobe-app.js`,
  `/wardrobe-preview.js?v=…` (se ignora la query), `/wardrobe-b6178fca57b6.gz`,
  `/export-f5626d75adfe-{0,1}.bin`, `/assets/**` (opcional) y
  `POST /cdn-cgi/rum` → 204/404; el resto 404.

### 2.3 JS que inyecta la app original (texto literal)

- **Ocultar UI** (al cargar): CSS con `#welcome-overlay,#preview-message,…{display:none!important}`
  y `#viewport{height:100%!important;min-height:320px!important}`;
  `document.documentElement.appendChild(style)`.
- **Readiness** (polling): devuelve
  `'listo=' + (alokPreviewReady===true) + ' canvas=' + n + ' wardrobe=' + typeof window.alokWardrobe + ' export=' + typeof window.alokExport + ' tres=' + typeof window.__THREE__ + ' msg=' + …`.
  Se considera listo `listo=true` + `wardrobe=object` + `export=function`.
- **Selección** (`setSelection`): `var sel = {…JSON…};` asigna
  `document.getElementById(k).value = String(sel[k])`, fija
  `#version = 'ios-normal'`, `window.currentAlokVersion='ios-normal'`,
  `alokWardrobe.getVersion=()=>'ios-normal'` y dispara
  `new CustomEvent('wardrobe-change',{detail:sel})`.
- **Export** (`generate`): `alokEnsureExport(function(){}, undefined)` y después
  `alokExport(sel, ver, function(){})`; con `fflate.unzipSync(bytes)` saca las
  entradas y por cada una manda
  `window.webkit.messageHandlers.skin.postMessage(JSON.stringify({files:[{n:name,d:btoa(bytes)}]}))`;
  errores como `'ERR:zip'` o `'ERR:'+mensaje`.

### 2.4 Selección, catálogo y versiones

- Selección: `[String:Int]` con claves `hair, top, bottom, shoes, mask, face,
  action`; el entero es el **índice global** en
  `alokWardrobe.assets.itemCatalog[campo]` (no el índice del `<select>` filtrado).
- Versiones: `ios-normal` → FF normal (`com.dts.freefireth`); `ios-max` → FF
  MAX (`com.dts.freefiremax`). Misma ruta destino dentro del contenedor.
- Catálogo real: 228 ítems (hair 48, top 52, bottom 45, shoes 27, mask 24,
  face 3, action 29), con `itemCatalog[campo][i] = {id,name,default,…}` y
  `versionInventory[version][campo] = [ids]`. En runtime se obtiene del propio
  motor con `evaluateJavaScript("JSON.stringify({itemCatalog:…,versionInventory:…})")`
  (una sola fuente de verdad; no se empaqueta `catalog.json` en el IPA).
  `SkinCatalog.swift` aporta el nombre en español por `id` cuando exista.

### 2.5 Inyección

- `alokExport` devuelve un ZIP (`level:0`) con 2 entradas para `ios-normal`:
  1. `Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/optionalab_avatar_66.1GZrX1l5Sm~2FgqXYqB7dDyULWdn4~3D` (UnityFS, 2.554.373 B)
  2. `Bản quyền mod thuộc về nminhios - MOD SKIN FF.TXT` (59 B, copyright)
  Para `ios-max` la entrada 1 es
  `…/optionalab_avatar_66.PB9xjBkeW6coem1hSCiGvokg7O8~3D` (1.884.719 B).
- **Solo se escriben** las entradas cuya ruta empieza por `Documents/` (el .TXT
  se ignora). La ruta real es `contenedorFF + "/" + ruta_relativa`.
- El original en iOS 27 exige su túnel (AFC/RSD vía Network Extension). JARVIS
  **no** tiene túnel: usa su propia vía (`ContainerResolver` + MCM/bad_query/
  worse_query). Si no hay acceso, se muestra el motivo de `SupportPolicy` y no se
  escribe nada (sin crash).

## 3. Contrato de integración propuesto (Swift exacto)

Todos los tipos nuevos viven en `Sources/Features/Skins/`. Reglas: iOS 17,
Swift 5.9, sin dependencias externas, `@MainActor` para lo que toca UI/WKWebView,
`async/await` con `withCheckedContinuation` y timeouts explícitos.

### 3.1 `SkinAssets.swift` (descarga + caché)

```swift
/// Un archivo del motor web, con su URL y el nombre local que pide la página.
struct SkinAssetFile: Sendable {
    let id: String          // "index_xhr", "wardrobe-app", …
    let remoteURL: URL      // base64 → Obfuscated
    let localName: String   // "index_xhr.html", …
    let contentType: String
    let expectedBytes: Int64
    let required: Bool      // false = skinassets.pack (solo si se activa)
}

enum SkinAssets {
    static let files: [SkinAssetFile]
    static var requiredFiles: [SkinAssetFile] { files.filter(\.required) }
    /// Application Support/JARVIS/SkinsEngine (excluida de iCloud backup).
    static func cacheDirectory() throws -> URL
    static func localURL(for file: SkinAssetFile) throws -> URL
    static func isCached(_ file: SkinAssetFile) -> Bool     // existe + tamaño exacto
    static func missingFiles() -> [SkinAssetFile]
    /// Descarga los que falten; `progress` recibe 0…1 agregado (bytes).
    static func ensureDownloaded(progress: @escaping (Double) -> Void) async throws
    /// Borra la caché (botón «Liberar caché de Skins»).
    static func purge() throws
    /// Bytes ya descargados (para mostrar el estado).
    static var cachedBytes: Int64
}
```

- `URLSessionConfiguration.ephemeral`, `timeoutIntervalForResource = 300`,
  `requestCachePolicy = .reloadIgnoringLocalCacheData`; escritura con
  `Data.write(to:options:.atomic)` en `.tmp` dentro del propio directorio de
  caché y `rename` (si el archivo quedó a medias se descarta y se re-descarga).
- Comprobación de tamaño exacto (`expectedBytes`); si no coincide → error
  `SkinError.assetDownloadFailed(nombre)` y se borra el parcial.
- `skinassets.pack` incluido en `files` con `required: false`; el MVP no lo
  descarga. Activar = `true` y servir `/assets/**` (parser `[u32][nombre][u32][datos]`).

### 3.2 `SkinLocalServer.swift` (HTTP en 127.0.0.1)

```swift
final class SkinLocalServer {
    private(set) var port: UInt16 = 0
    var onReady: ((UInt16) -> Void)?
    var onError: ((String) -> Void)?
    /// Arranca en 127.0.0.1 con puerto efímero (NWListener en puerto 0).
    func start() throws
    func stop()
}
```

- `NWParameters.tcp`, `allowLocalEndpointReuse = true`, `NWListener(using:on: 0)`;
  en `.ready` lee `listener.port` y fija `port`.
- Parseo HTTP manual (patrón `ShareServer.receive/parse`), GET y HEAD:
  - ruta `"/"` → 200 con un HTML mínimo/redirect a `index_xhr.html` (opcional);
  - `"/index_xhr.html"`, `"/wardrobe-app.js"`, `"/wardrobe-preview.js"`,
    `"/wardrobe-b6178fca57b6.gz"`, `"/export-…-{0,1}.bin"` desde caché;
  - `"/assets/**"` → 200 desde `skinassets.pack` si está descargado; si no 404;
  - `POST /cdn-cgi/rum` → 204; resto → 404.
  - Cabeceras: `Content-Type` por extensión, `Content-Length:`, `CORS *`,
    `Cache-Control: no-store`, `Connection: close`.
- El servidor escucha **solo loopback** (no requiere permiso de red local ni
  `NSLocalNetworkUsageDescription`); no usa Bonjour.

### 3.3 `SkinWebEngine.swift` (WKWebView + bridge)

```swift
struct SkinExportFile: Sendable {
    let path: String   // "Documents/…/optionalab_avatar_66…~3D"
    let data: Data
}

enum SkinReadyState: Equatable {
    case idle, downloading(Double), loadingPreview, ready, failed(String)
}

@MainActor
final class SkinWebEngine: NSObject, ObservableObject,
                           WKScriptMessageHandler, WKNavigationDelegate {
    static let shared = SkinWebEngine()

    @Published private(set) var webView: WKWebView?   // lo embebe SkinsView
    @Published private(set) var state: SkinReadyState = .idle

    let selectionVersionKey = "jarvis.skin.version.v1" // "ios-normal"/"ios-max"

    /// Descarga si hace falta, arranca el server, crea el WKWebView y espera
    /// "listo=true". `progress` = 0…1 (descarga + carga de la página).
    func ensureReady(progress: @escaping (Double) -> Void) async throws
    func reload()                                   // tras matar el proceso web
    /// Inyecta la selección (índices globales) y la versión; no espera.
    func setSelection(_ selection: [String: Int], version: String)
    /// Inyecta el snippet de export y espera el mensaje del bridge.
    /// Timeout 120 s (primera generación ≈14 s en el original).
    func generate(selection: [String: Int], version: String) async throws -> [SkinExportFile]
    /// Catálogo real desde `alokWardrobe.assets` (JSON por evaluateJavaScript).
    func loadCatalog() async throws -> SkinCatalogSnapshot
    func shutdown()
}
```

- Configuración: `WKWebViewConfiguration` con
  `userContentController.add(self, name: "skin")`,
  `preferences.javaScriptCanOpenWindowsAutomatically = false`,
  `allowsInlineMediaPlayback = true`, `mediaTypesRequiringUserActionForPlayback = []`,
  `webView.isOpaque = false`, `backgroundColor = .clear`,
  `scrollView.isScrollEnabled = false`; `navigationDelegate = self`.
- Carga `URLRequest(url: URL(string: "http://127.0.0.1:\(port)/index_xhr.html")!)`.
  En `didFinish` inyecta el CSS de ocultado y arranca el polling de readiness
  cada 0,5 s (máx. 120 intentos).
- Bridge `userContentController(_:didReceive:)`:
  - `"ERR:zip"` → `SkinError.exportFailed("ZIP del motor no válido")`;
  - `"ERR:…"` → `SkinError.exportFailed(detalle)`;
  - JSON `{files:[{n,d}]}` → decodifica base64 a `[SkinExportFile]` y resuelve
    la `CheckedContinuation` pendiente.
- `generate` compone el snippet export (interpolando JSON de selección y la
  versión) y lo evalúa; si `evaluateJavaScript` devuelve error → `SkinError`.
- `setSelection` compone el snippet sel; tolera webView no listo (no-op).
- `selectionVersionKey` en `@AppStorage` externo (la UI fija la versión).
- `webViewWebContentProcessDidTerminate` → `reload()` y `state = .failed` si no
  se recupera (WKWebView puede morir al volver del background).
- Los snippets viven como `private static let` con los textos literales de
  `NATIVE-JS-BINARIO.md` (interpolación `\(json)` / `\(version)`).

### 3.4 `SkinCatalogRuntime.swift` (catálogo real)

```swift
struct SkinEngineItem: Codable, Sendable {
    let id: String
    let name: String
    let isDefault: Bool
    let globalIndex: Int
    let availableInIOSNormal: Bool
    let availableInIOSMax: Bool
}

struct SkinCategoryRuntime: Identifiable, Sendable {
    let id: String                 // hair/top/bottom/shoes/mask/face/action
    let title: String              // "Cabello", "Camiseta", …
    let items: [SkinEngineItem]    // en orden de itemCatalog (= índice global)
}

struct SkinCatalogSnapshot: Sendable {
    let characterID: String        // "alok"
    let categories: [SkinCategoryRuntime]
}

enum SkinCatalogRuntime {
    /// JSON con itemCatalog + versionInventory; se fusiona con los nombres
    /// españoles de `SkinCatalog` (por `id`) y se marca disponibilidad por versión.
    static func makeSnapshot(json: Data) throws -> SkinCatalogSnapshot
    static let categoryTitles: [String: String]
    static let categoryOrder: [String]   // hair, top, bottom, shoes, mask, face, action
}
```

- Sin catálogo no hay picker: `SkinsView` pinta `EmptyState` + «Reintentar» si
  el motor no está listo. Esto evita duplicar `catalog.json` (150 KB) y evita
  desincronizaciones: el índice debe ser exactamente el del motor.
- `SkinCatalog.items`/`SkinOption` actuales quedan como **diccionario de
  etiquetas** `[String: String]` (id → nombre español) + `isDefault` de respaldo.

### 3.5 `SkinInjector.swift`

```swift
enum SkinGameVersion: String, CaseIterable, Identifiable {
    case normal = "ios-normal"   // com.dts.freefireth
    case max = "ios-max"         // com.dts.freefiremax
    var id: String { rawValue }
    var title: String { self == .normal ? "NORMAL" : "MÁX" }
    var bundleID: String { self == .normal ? "com.dts.freefireth" : "com.dts.freefiremax" }
}

struct SkinInjectionRecord: Codable, Sendable {
    let id: UUID
    let date: Date
    let version: String
    let files: [String]            // rutas absolutas escritas
    let fileReplaceRecordIDs: [UUID]
}

enum SkinInjector {
    /// Filtra entradas válidas, resuelve el contenedor y escribe con
    /// FileReplaceService.replace (backup + verificación). Progreso 0…1.
    static func inject(files: [SkinExportFile],
                       version: SkinGameVersion,
                       progress: @escaping (Double) -> Void) throws -> SkinInjectionRecord
    static func lastRecord() -> SkinInjectionRecord?
    /// Pre-chequeo para la UI: motivo si no se puede inyectar, nil si se puede.
    static func blockers(version: SkinGameVersion) -> String?
}
```

Reglas de validación por entrada:
- Debe empezar por `Documents/` (si no, se ignora: el .TXT de copyright).
- Sin `..`, sin `\`, sin componentes vacíos, sin caracteres de control.
- `targetPath = containerRoot.path + "/" + rutaRelativa` y se llama a
  `FileReplaceService.replace(targetPath:payload:bundleID:appName:backupRequested:true)`
  (que valida containment, symlinks, tipo de destino y verifica SHA-256).
- Se escribe de una en una; si una falla, se aborta con el error y las ya
  escritas permanecen registradas (`FileReplace` permite restaurarlas). Mensaje
  final en español con nº de archivos y bytes.
- `inject` corre en `Task.detached`/background (no bloquea el hilo principal).
- `blockers`: `SupportPolicy.rejectionReason` (iOS no soportado) →
  «Este iOS no permite escribir en el contenedor…»; si `ContainerResolver`
  falla → «No se encontró Free Fire…»; siempre sin crash.

### 3.6 `SkinsView.swift` (UI)

```swift
struct SkinsView: View {
    @EnvironmentObject private var state: AppState
    @StateObject private var model = SkinsStudioModel()
    // header (ScreenHeader "ESTUDIO 3D"), tarjeta preview (SkinPreviewWebView),
    // chips de categoría + lista/grid de opciones, toggle NORMAL/MÁX,
    // botón GENERAR E INYECTAR (PrimaryButton), barra de progreso,
    // banner de estado/errores, footer de riesgos.
}

@MainActor
final class SkinsStudioModel: ObservableObject {
    @Published var snapshot: SkinCatalogSnapshot?
    @Published var selection: [String: Int]
    @Published var version: SkinGameVersion
    @Published var phase: SkinStudioPhase   // idle/downloading/preparing/ready/generating/injecting/success/failure
    @Published var progress: Double
    @Published var statusText: String
    @Published var lastError: String?
    func prepare()
    func select(category: String, index: Int)
    func generateAndInject()
}
```

- `SkinPreviewWebView: UIViewRepresentable` embebe
  `SkinWebEngine.shared.webView` (si aún no existe, pinta un placeholder con
  `ProgressBar`); `.frame(height:)` con aspect ratio 3:4 y `clipShape`.
- La selección se persiste en `SkinSelectionStore` (v2: `[String:Int]` índices
  globales + versión), y cada cambio llama `setSelection` (debounce 150 ms).
- Estados y textos en español: «Descargando assets de Skins… %»,
  «Preparando el motor…», «Generando tu skin…», «Inyectando en el juego…»,
  «Inyectado correctamente.»; errores de `SkinError`/`FileReplaceError`/
  `PatchEngineError`/`SupportPolicy`.
- Mientras no haya motor: `EmptyState("Motor de Skins no disponible", …)` con
  botón Reintentar; la pestaña nunca crashea ni bloquea el resto de la app.
- `AppState.appendLog` + `showToast` al terminar (mismo patrón que parches).

### 3.7 Errores

```swift
enum SkinError: LocalizedError {
    case engineUnavailable(String)        // iOS sin acceso / backend
    case assetDownloadFailed(String)      // archivo + motivo
    case previewTimeout                   // no llegó "listo=true"
    case previewFailed(String)            // ERR en el motor
    case exportTimeout
    case exportFailed(String)             // ERR:zip / ERR:…
    case containerUnavailable(String)     // Free Fire no instalado/accesible
    case unsafePath(String)               // entrada del ZIP no permitida
    case writeFailed(String)              // FileReplaceService
}
```

## 4. Flujo completo

1. Abrir pestaña Skins → `SkinsStudioModel.prepare()`:
   `SkinAssets.ensureDownloaded` (progreso) → `SkinLocalServer.start()` →
   `SkinWebEngine.ensureReady` (crear WKWebView, cargar
   `http://127.0.0.1:<puerto>/index_xhr.html`, inyectar CSS, polling) →
   `loadCatalog()` → UI lista.
2. Cambiar categoría/opción → `setSelection(selection, version)`.
3. Pulsar GENERAR/INYECTAR → `generate()` (snippet export; progreso
   indefinido ~14 s la 1.ª vez) → `[SkinExportFile]` → `SkinInjector.inject`
   (progreso por archivo) → registro + toast/log → estado OK con nombres
   elegidos.
4. Errores en cualquier paso → mensaje concreto en español; el motor/preview
   sigue usable; sin crash.

## 5. Plan de archivos

**Nuevos** (`Sources/Features/Skins/…`):

1. `SkinsEngine/SkinAssets.swift`
2. `SkinsEngine/SkinLocalServer.swift`
3. `SkinsEngine/SkinWebEngine.swift`
4. `SkinsEngine/SkinCatalogRuntime.swift`
5. `SkinsEngine/SkinInjector.swift`
6. `SkinsStudioModel.swift`
7. `SkinPreviewWebView.swift` (UIViewRepresentable del WKWebView)

**Modificados:**

- `Sources/Features/Skins/SkinsView.swift` (sustituido por el estudio).
- `Sources/Features/Skins/SkinCatalog.swift` (etiquetas por `id`; store v2 con
  índices globales + versión).
- `Sources/Features/Skins/SkinTexture.swift` (targets de `files.json`, solo si
  se hace la galería; opcional).
- `Sources/Features/Skins/SkinSelectionExporter.swift`,
  `SkinCharacterPreview.swift`: sin cambios (legado compilado).
- `project.yml`: quitar exclusiones de `Features/Skins/*`; ATS; versión.
- `CAMBIOS-0.10.0.md`, `docs/SKINS.md` (nuevos).
- `.github/workflows/build-unsigned-ipa.yml`: sin cambios (el bump va por
  `project.yml` y la IPA se nombra con la versión real).

## 6. project.yml: ATS y versión

`INFOPLIST_KEY_*` no soporta diccionarios anidados y `NSAppTransportSecurity`
es un diccionario. **Decisión final (plan B, adoptada):** se mantiene
`GENERATE_INFOPLIST_FILE: "YES"` (cero riesgo de perder claves del `Info.plist`)
y la excepción ATS se inyecta en la IPA desde el workflow de GitHub Actions con
`PlistBuddy`, justo después de compilar y antes de sellar hashes/empaquetar:

```bash
/usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity dict" "$APP/Info.plist"
/usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" "$APP/Info.plist"
/usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoadsInWebContent bool true" "$APP/Info.plist"
```

- Solo se relaja ATS para **web content** y red local (el loopback del servidor
  de Skins); el `URLSession` de la app sigue con las mismas reglas HTTPS y
  pinning del servidor del Estudio.
- El paso de verificación de la IPA falla si `NSAppTransportSecurity` no está
  presente, así que una build sin la excepción nunca se publica.
- Las builds locales/codemagic (no son el canal de entrega) necesitarían el
  mismo `PlistBuddy`; está documentado en `docs/SKINS.md`.
- `project.yml`: quitar las 4 exclusiones de `Features/Skins/*` (hecho) y bump
  a `MARKETING_VERSION: "0.10.0"`, `CURRENT_PROJECT_VERSION: "97"` (único sitio
  que lee el workflow).
- Nota: `project-kernel.yml` (build privada con kernel) mantiene las mismas
  exclusiones de Skins; para que esa build siga compilando hay que quitar las 4
  líneas igual que en `project.yml` (fuera de este cambio, coordinado con el
  Lead).

## 7. Riesgos de compilación sin Mac local (CI) y reglas

- Sin `swiftc`/Xcode en Windows: solo la CI (macos-15) valida. Escribir Swift
  conservador:
  - APIs disponibles en iOS 17; nada de `@Observable`, `Observation`, macros,
    `.scrollTargetBehavior` (iOS 17 sí, pero no hace falta), ni APIs iOS 18.
  - `async/await` + `withCheckedContinuation` (evitar actores personalizados);
    `@MainActor` solo en clases de UI/WKWebView; `Task.detached` para I/O.
  - Tipos explícitos en cierres problemáticos; sin `some View` en propiedades
    estáticas raras; sin dependencias de paquetes.
  - `NWListener`/`NWConnection` de `Network.framework` (ya usado en ShareServer).
  - `WKScriptMessageHandler` retiene `self`: romper el ciclo en `shutdown()`
    (`removeScriptMessageHandler(forName:)`) y usar `[weak self]` en cierres.
- Riesgo ATS/Info.plist: validar la IPA en CI (`PlistBuddy -c "Print
  :NSAppTransportSecurity"`); si falta, pasar al plist explícito completo.
- Riesgo de memoria: la página descomprime ~40 MB y genera ZIPs; mantener una
  sola instancia de `SkinWebEngine` y liberarla al salir del tab (o reutilizarla).
- Riesgo de proceso web muerto en background: `didTerminate` → recargar.
- Riesgo de romper Aim/Probador/parches: no se toca `AppState`, `PatchEngine`
  ni `project-kernel.yml`; `project.yml` solo cambia exclusiones/plist/versión.

## 8. Publicación y build (coordinación con build-qa)

- build-qa publica el árbol `oyesiri-skins` por API de GitHub (script ya
  probado) en `hypersex882/oyesiri-app`; el push a `main` dispara
  `.github/workflows/build-unsigned-ipa.yml` (macos-15, XcodeGen, Release
  iphoneos, unsigned) y publica el artefacto `oyesiri-unsigned-ipa`.
- Versión esperada: `Jarvis-0.10.0-97-public-unsigned.ipa`.
- Validación obligatoria de la IPA: `CFBundleShortVersionString == 0.10.0`,
  `CFBundleVersion == 97`, `Payload/OyeSiri.app/OyeSiri` ejecutable,
  `NSAppTransportSecurity` presente, `strings` del binario con
  `skin`, `wardrobe`, `alok` (código Skins incluido) y sin archivos del motor
  (los assets grandes no van en el IPA). SHA-256 publicado.
- Antes de publicar: compilar localmente **no** es posible; el primer build de
  CI es la verificación. Si falla, se corrige y se relanza (mismo pipeline).

## 9. Criterios de aceptación (MVP)

1. La pestaña Skins muestra el preview 3D del motor y no rompe el layout P0.
2. Primera apertura descarga los archivos con progreso; siguientes aperturas
   reutilizan caché (no re-descargan).
3. El catálogo real aparece por categorías (228 ítems; filtrado por versión) y
   la selección persiste entre aperturas.
4. GENERAR/INYECTAR produce el bundle y lo escribe en
   `Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/…`
   del contenedor correcto (NORMAL/MAX), con backup y verificación SHA-256.
5. Errores de red/disco/iOS/contenedor en español, sin crash; iOS 27 sin acceso
   muestra el motivo claro.
6. Build CI 0.10.0 (97) verde y IPA descargable; Aim/Probador/parches intactos.

## 10. Pendientes / decisiones documentadas

- `skinassets.pack`: descarga desactivada por defecto (26 MB, solo UI). El
  servidor devuelve 404 en `/assets/**`; activarlo es una bandera.
- Galería de texturas: implementación posterior (descarga de
  `optionalab_avatar_38/66` de `files.json` y escritura con el mismo
  `SkinInjector`); `SkinTexture.swift` queda con los `targetFileName` reales de
  `files.json`.
- «Restaurar skin»: los `FileReplaceRecord` quedan registrados y
  `SkinInjectionRecord` guarda la lista; falta un botón/hoja para deshacer.
- Si `REF-WEB-SPEC.md`/`REF-BINARY-SPEC.md` contradicen puerto/rutas/tipos del
  servidor, el cambio queda confinado a `SkinLocalServer`/`SkinWebEngine`
  (contrato del resto igual).
- Login/licencia: por decisión de producto el preview y la generación funcionan
  sin sesión del Estudio (son locales); la UI avisa del riesgo y del baneo. Si
  se quiere exigir licencia, se añade un gate en `SkinsStudioModel.prepare()`
  (no requiere tocar la UI).
