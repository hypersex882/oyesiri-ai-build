# Skins (0.10.0)

Documento técnico y de uso de la pestaña **Skins** de JARVIS. A partir de la
0.10.0 la pestaña deja de ser un placeholder y replica el estudio de la app de
referencia (EasyCheats / HyperSex): preview 3D del personaje con el motor web
original, catálogo real del juego y generación/inyección del bundle del skin en
el contenedor de Free Fire.

## 1. Cómo funciona (resumen)

```
Usuario abre Skins
      │
      ▼
SkinStudioModel.prepare()
      │ 1) SkinAssets.ensureDownloaded   → descarga 6 archivos del motor (~38,7 MB)
      │                                     a Application Support/JARVIS/SkinsEngine
      │ 2) SkinWebEngine.ensureReady      → SkinLocalServer (127.0.0.1:<puerto aleatorio>)
      │                                     + WKWebView carga /index_xhr.html
      │ 3) SkinWebEngine.loadCatalogJSON  → catálogo real (228 ítems)
      ▼
Catálogo + selección (persistente)  ──► SkinWebEngine.setSelection(...)
      │                                     (selectores + wardrobe-change)
      ▼
GENERAR E INYECTAR
      │ 4) SkinWebEngine.generate(...)    → JSON {files:[{n,d}]} por messageHandler "skin"
      │ 5) SkinInjector.inject(...)       → FileReplaceService escribe cada entrada
      │                                     "Documents/…" en el contenedor de Free Fire
      ▼
Mensaje de éxito/error en español
```

Nada del motor se empaqueta en el IPA: los archivos se descargan la primera vez
y se reutilizan (caché por tamaño exacto). El servidor local escucha **solo** en
loopback, sin permisos de red local ni Bonjour.

## 2. Archivos del motor

| Archivo local | Bytes | Qué es |
|---|---:|---|
| `index_xhr.html` | 230.654 | página del estudio (auto-arranca: pide el `.gz`, inyecta los JS) |
| `wardrobe-app.js` | 14.873 | bootstrap del wardrobe |
| `wardrobe-preview.js` | 528.208 | preview three.js |
| `wardrobe-b6178fca57b6.gz` | 5.789.396 | assets 3D comprimidos |
| `export-f5626d75adfe-0.bin` | 16.000.000 | payload de export (parte 1) |
| `export-f5626d75adfe-1.bin` | 14.708.227 | payload de export (parte 2) |
| `skinassets.pack` (opcional) | 26.211.832 | iconos de la UI de la página; **no se descarga** |

- El servidor local sirve esos nombres en la raíz con su `Content-Type`,
  `Content-Length`, `Access-Control-Allow-Origin: *` y `Cache-Control: no-store`.
- `skinassets.pack` está desactivado (`SkinAssets.includesOptionalAssetPack`):
  ahorra 26 MB y el preview/generación no lo necesitan (los `<img>` de la UI
  oculta dan 404 y la página sigue). Activarlo implica descargarlo y servir
  `/assets/**` desde el pack (`[u32 len][nombre][u32 tamaño][datos]`).
- Si los archivos cambian en el servidor, hay que actualizar
  `SkinAssets.files` (URL/bytes); la caché vieja se invalida por tamaño.

## 3. Uso en el iPhone

1. Abre JARVIS y entra en **Skins**. La primera vez verás el progreso de
   descarga (~38 MB): déjalo terminar (Wi-Fi recomendado).
2. Toca una categoría (Cabello, Camiseta, …) y elige una opción: el preview 3D
   se actualiza al momento.
3. Elige el juego de destino: **NORMAL** (Free Fire) o **MÁX** (Free Fire MAX).
4. Pulsa **GENERAR E INYECTAR SKIN**. La primera generación tarda ~13-14 s
   (el motor carga el payload de 40 MB); las siguientes ~1 s.
5. Al terminar verás «Skin inyectado correctamente». Abre el juego y espera a
   que cargue el personaje. Cierra y vuelve a abrir el juego si no lo ves.
6. La selección se guarda entre aperturas; la caché del motor también.

Requisitos: Free Fire (o MAX) instalado en el mismo iPhone y un iOS donde el
motor de parches de JARVIS tenga acceso al contenedor (ver matriz en
`docs/MOTOR-INYECCION.md`; iOS 26.0-26.6.1 siempre que el backend esté
disponible; iOS 26.7+/27.x requiere App Group en la firma). Si no hay acceso,
la app lo dice y no escribe nada.

## 4. Qué se escribe exactamente

`alokExport(selection, 'ios-normal'|'ios-max')` devuelve un ZIP con:

1. `Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/optionalab_avatar_66.…`
   — bundle UnityFS del avatar (≈ 2,55 MB en NORMAL, ≈ 1,88 MB en MÁX).
2. Un `.TXT` de copyright — **se ignora** (no empieza por `Documents/`).

JARVIS valida cada entrada (prefijo `Documents/`, sin `..`, sin `\`, sin
caracteres de control) y la escribe en:

```
<contenedor de Free Fire>/Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/…
```

con `FileReplaceService.replace`:
- si el archivo no existe, lo crea (directorio incluido);
- si existe, guarda antes una copia verificada del original en
  `Documents/JARVIS/FileReplaceBackups` y verifica el SHA-256 escrito;
- valida que la ruta quede dentro del contenedor y no atraviese symlinks.

El registro de operaciones queda en el log del reemplazo de archivos, de modo
que una próxima versión puede ofrecer un botón «Restaurar skin original».

## 5. iOS 27 y el «túnel»

La app original usa en iOS 27 un túnel (Network Extension) para escribir en
contenedores ajenos. **JARVIS no lleva túnel**: usa su vía propia (MCM /
bad_query / worse_query / kernel) y aplica la matriz de `SupportPolicy`.

- Si `SupportPolicy.rejectionReason` no es `nil`, el botón muestra el motivo y
  no se ejecuta la generación (evita esperar 14 s para un error).
- Si el contenedor no se puede resolver/abrir, el mensaje es claro:
  «No se pudo abrir el contenedor de Free Fire…» con el detalle del motor.
- El preview y la descarga del motor funcionan igual aunque la inyección no
  esté disponible.

## 6. Errores frecuentes

| Mensaje | Causa / solución |
|---|---|
| No se pudo descargar «…» | Red caída o host bloqueado; comprueba conexión y Reintentar. |
| La preview 3D tardó demasiado | Proceso web lento/muerto; Reintentar (la caché se conserva). |
| El catálogo del motor llegó dañado/vacío | Respuesta del motor inesperada; Reintentar. |
| El motor no pudo generar el skin… | Error interno del motor (versión/asset); revisa log de la app. |
| No se pudo abrir el contenedor de Free Fire | Juego no instalado, bundle distinto o backend sin App Group; ver `MOTOR-INYECCION.md`. |
| No se pudo escribir el skin en Free Fire | Permisos del backend o archivo cambiado; Reintentar. |
| Este iOS no permite escribir en el contenedor… | Matriz de soporte: iOS 17/18 requieren build kernel privada; 26.7+/27.x requieren App Group en la firma. |

## 7. ATS (solo para builds)

El `WKWebView` carga `http://127.0.0.1:<puerto>/index_xhr.html`, así que el
`Info.plist` de la IPA necesita:

```
NSAppTransportSecurity
  NSAllowsLocalNetworking = true
  NSAllowsArbitraryLoadsInWebContent = true
```

`project.yml` usa `GENERATE_INFOPLIST_FILE=YES`, que no admite diccionarios
anidados; por eso el workflow `.github/workflows/build-unsigned-ipa.yml` los
inyecta con `PlistBuddy` después de compilar y **falla** si no están (nunca se
publica una IPA sin ATS). Si se compila por Codemagic localmente, hay que
añadir el mismo bloque `PlistBuddy` a `codemagic.yaml`.

## 8. Código

| Archivo | Responsabilidad |
|---|---|
| `SkinsEngine/SkinTypes.swift` | `SkinGameVersion`, `SkinExportFile`, `SkinError`. |
| `SkinsEngine/SkinAssets.swift` | URLs, descarga con progreso, caché y validación por tamaño. |
| `SkinsEngine/SkinLocalServer.swift` | HTTP en 127.0.0.1 con `NWListener`. |
| `SkinsEngine/SkinWebEngine.swift` | `WKWebView`, bridge `skin`, snippets JS, readiness, catálogo y export. |
| `SkinsEngine/SkinInjector.swift` | Validación de rutas + escritura en el contenedor con `FileReplaceService`. |
| `SkinCatalogRuntime.swift` | Parser del catálogo real, nombres en español y ajuste por versión. |
| `SkinsStudioModel.swift` | Estados (descarga/preparado/generando/inyectando/éxito/error), persistencia y flujo. |
| `SkinPreviewWebView.swift` | `UIViewRepresentable` que embebe el WKWebView del motor. |
| `SkinsView.swift` | Interfaz del estudio (design system P0). |
| `SkinCatalog.swift` | Catálogo local de etiquetas en español por `id` (capa de nombres). |
| `SkinTexture.swift` | Galería de texturas (pendiente de activar en una próxima build). |

## 9. Pruebas recomendadas (dispositivo)

1. Primera apertura: descarga completa, preview 3D y catálogo visible.
2. Segunda apertura: sin descarga (usa caché) y preview en < 5 s.
3. Cambio de categoría/opción: el personaje cambia al momento.
4. Cambio NORMAL↔MÁX: el inventario se repuebla y el resumen muestra la versión.
5. GENERAR con selección por defecto: 1 archivo escrito + mensaje OK.
6. GENERAR con otra selección: el bundle cambia (tamaño/fecha en el contenedor).
7. Matar la app a mitad de descarga: al volver, retoma solo los archivos
   incompletos.
8. iOS sin soporte de contenedor: el botón muestra el motivo y no hay crash.
9. Aim/Probador/parches siguen funcionando igual tras usar Skins.

## 10. Limitaciones conocidas (MVP)

- Galería de texturas (4) preparada pero no activada en esta build.
- `skinassets.pack`: desactivado (26 MB de iconos de la UI oculta).
- Sin botón «restaurar skin» todavía: los `FileReplaceRecord` se guardan y
  `FileReplaceService.restore(record:)` está listo para una próxima versión.
- Los nombres de opciones son los del motor; los que tienen etiqueta en
  `SkinCatalog.swift` se muestran en español.
