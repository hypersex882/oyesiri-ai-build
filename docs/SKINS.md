# Skins (0.10.0)

Documento tÃ©cnico y de uso de la pestaÃ±a **Skins** de JARVIS. A partir de la
0.10.0 la pestaÃ±a deja de ser un placeholder y replica el estudio de la app de
referencia (EasyCheats / HyperSex): preview 3D del personaje con el motor web
original, catÃ¡logo real del juego y generaciÃ³n/inyecciÃ³n del bundle del skin en
el contenedor de Free Fire.

## 1. CÃ³mo funciona (resumen)

```
Usuario abre Skins
      â”‚
      â–¼
SkinStudioModel.prepare()
      â”‚ 1) SkinAssets.ensureDownloaded   â†’ descarga 7 archivos del motor (~63,5 MB)
      â”‚                                     a Application Support/JARVIS/SkinsEngine
      â”‚ 2) SkinWebEngine.ensureReady      â†’ SkinLocalServer (127.0.0.1:<puerto aleatorio>)
      â”‚                                     + WKWebView carga /index_xhr.html
      â”‚ 3) SkinWebEngine.loadCatalogJSON  â†’ catÃ¡logo real (228 Ã­tems)
      â–¼
CatÃ¡logo + selecciÃ³n (persistente)  â”€â”€â–º SkinWebEngine.setSelection(...)
      â”‚                                     (selectores + wardrobe-change)
      â–¼
GENERAR E INYECTAR
      â”‚ 4) SkinWebEngine.generate(...)    â†’ JSON {files:[{n,d}]} por messageHandler "skin"
      â”‚ 5) SkinInjector.inject(...)       â†’ FileReplaceService escribe cada entrada
      â”‚                                     "Documents/â€¦" en el contenedor de Free Fire
      â–¼
Mensaje de Ã©xito/error en espaÃ±ol
```

Nada del motor se empaqueta en el IPA: los archivos se descargan la primera vez
y se reutilizan (cachÃ© por tamaÃ±o exacto). El servidor local escucha **solo** en
loopback, sin permisos de red local ni Bonjour.

## 2. Archivos del motor

| Archivo local | Bytes | QuÃ© es |
|---|---:|---|
| `index_xhr.html` | 230.654 | pÃ¡gina del estudio (auto-arranca: pide el `.gz`, inyecta los JS) |
| `wardrobe-app.js` | 14.873 | bootstrap del wardrobe |
| `wardrobe-preview.js` | 528.208 | preview three.js |
| `wardrobe-b6178fca57b6.gz` | 5.789.396 | assets 3D comprimidos |
| `export-f5626d75adfe-0.bin` | 16.000.000 | payload de export (parte 1) |
| `export-f5626d75adfe-1.bin` | 14.708.227 | payload de export (parte 2) |
| `skinassets.pack` | 26.211.832 | texturas WebP de la preview 3D (274 runtime + 8 iconos); el servidor local sirve `/assets/**` desde el pack |

- El servidor local sirve esos nombres en la raÃ­z con su `Content-Type`,
  `Content-Length`, `Access-Control-Allow-Origin: *` y `Cache-Control: no-store`.
- `skinassets.pack` lo sirve el servidor local en `/assets/**` parseando el
  contenedor en memoria (`[u32 len][nombre][u32 tamaÃ±o][datos]`). Es necesario
  para que la preview 3D cargue las texturas WebP; sin Ã©l `alokPreviewReady` no
  se activa y la preview queda sin texturas.
- Si los archivos cambian en el servidor, hay que actualizar
  `SkinAssets.files` (URL/bytes); la cachÃ© vieja se invalida por tamaÃ±o.

## 3. Uso en el iPhone

1. Abre JARVIS y entra en **Skins**. La primera vez verÃ¡s el progreso de
   descarga (~63,5 MB): dÃ©jalo terminar (Wi-Fi recomendado).
2. Toca una categorÃ­a (Cabello, Camiseta, â€¦) y elige una opciÃ³n: el preview 3D
   se actualiza al momento.
3. Elige el juego de destino: **NORMAL** (Free Fire) o **MÃX** (Free Fire MAX).
4. Pulsa **GENERAR E INYECTAR SKIN**. La primera generaciÃ³n tarda ~13-14 s
   (el motor carga el payload de 40 MB); las siguientes ~1 s.
5. Al terminar verÃ¡s Â«Skin inyectado correctamenteÂ». Abre el juego y espera a
   que cargue el personaje. Cierra y vuelve a abrir el juego si no lo ves.
6. La selecciÃ³n se guarda entre aperturas; la cachÃ© del motor tambiÃ©n.

Requisitos: Free Fire (o MAX) instalado en el mismo iPhone y un iOS donde el
motor de parches de JARVIS tenga acceso al contenedor (ver matriz en
`docs/MOTOR-INYECCION.md`; iOS 26.0-26.6.1 siempre que el backend estÃ©
disponible; iOS 26.7+/27.x requiere App Group en la firma). Si no hay acceso,
la app lo dice y no escribe nada.

## 4. QuÃ© se escribe exactamente

`alokExport(selection, 'ios-normal'|'ios-max')` devuelve un ZIP con:

1. `Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/optionalab_avatar_66.â€¦`
   â€” bundle UnityFS del avatar (â‰ˆ 2,55 MB en NORMAL, â‰ˆ 1,88 MB en MÃX).
2. Un `.TXT` de copyright â€” **se ignora** (no empieza por `Documents/`).

JARVIS valida cada entrada (prefijo `Documents/`, sin `..`, sin `\`, sin
caracteres de control) y la escribe en:

```
<contenedor de Free Fire>/Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/â€¦
```

con `FileReplaceService.replace`:
- si el archivo no existe, lo crea (directorio incluido);
- si existe, guarda antes una copia verificada del original en
  `Documents/JARVIS/FileReplaceBackups` y verifica el SHA-256 escrito;
- valida que la ruta quede dentro del contenedor y no atraviese symlinks.

El registro de operaciones queda en el log del reemplazo de archivos, de modo
que una prÃ³xima versiÃ³n puede ofrecer un botÃ³n Â«Restaurar skin originalÂ».

## 5. iOS 27 y el Â«tÃºnelÂ»

La app original usa en iOS 27 un tÃºnel (Network Extension) para escribir en
contenedores ajenos. **JARVIS no lleva tÃºnel**: usa su vÃ­a propia (MCM /
bad_query / worse_query / kernel) y aplica la matriz de `SupportPolicy`.

- Si `SupportPolicy.rejectionReason` no es `nil`, el botÃ³n muestra el motivo y
  no se ejecuta la generaciÃ³n (evita esperar 14 s para un error).
- Si el contenedor no se puede resolver/abrir, el mensaje es claro:
  Â«No se pudo abrir el contenedor de Free Fireâ€¦Â» con el detalle del motor.
- El preview y la descarga del motor funcionan igual aunque la inyecciÃ³n no
  estÃ© disponible.

## 6. Errores frecuentes

| Mensaje | Causa / soluciÃ³n |
|---|---|
| No se pudo descargar Â«â€¦Â» | Red caÃ­da o host bloqueado; comprueba conexiÃ³n y Reintentar. |
| La preview 3D tardÃ³ demasiado | Proceso web lento/muerto; Reintentar (la cachÃ© se conserva). |
| El catÃ¡logo del motor llegÃ³ daÃ±ado/vacÃ­o | Respuesta del motor inesperada; Reintentar. |
| El motor no pudo generar el skinâ€¦ | Error interno del motor (versiÃ³n/asset); revisa log de la app. |
| No se pudo abrir el contenedor de Free Fire | Juego no instalado, bundle distinto o backend sin App Group; ver `MOTOR-INYECCION.md`. |
| No se pudo escribir el skin en Free Fire | Permisos del backend o archivo cambiado; Reintentar. |
| Este iOS no permite escribir en el contenedorâ€¦ | Matriz de soporte: iOS 17/18 requieren build kernel privada; 26.7+/27.x requieren App Group en la firma. |

## 7. ATS (solo para builds)

El `WKWebView` carga `http://127.0.0.1:<puerto>/index_xhr.html`, asÃ­ que el
`Info.plist` de la IPA necesita:

```
NSAppTransportSecurity
  NSAllowsLocalNetworking = true
  NSAllowsArbitraryLoadsInWebContent = true
```

`project.yml` usa `GENERATE_INFOPLIST_FILE=YES`, que no admite diccionarios
anidados; por eso el workflow `.github/workflows/build-unsigned-ipa.yml` los
inyecta con `PlistBuddy` despuÃ©s de compilar y **falla** si no estÃ¡n (nunca se
publica una IPA sin ATS). Si se compila por Codemagic localmente, hay que
aÃ±adir el mismo bloque `PlistBuddy` a `codemagic.yaml`.

## 8. CÃ³digo

| Archivo | Responsabilidad |
|---|---|
| `SkinsEngine/SkinTypes.swift` | `SkinGameVersion`, `SkinExportFile`, `SkinError`. |
| `SkinsEngine/SkinAssets.swift` | URLs, descarga con progreso, cachÃ© y validaciÃ³n por tamaÃ±o. |
| `SkinsEngine/SkinLocalServer.swift` | HTTP en 127.0.0.1 con `NWListener`. |
| `SkinsEngine/SkinWebEngine.swift` | `WKWebView`, bridge `skin`, snippets JS, readiness, catÃ¡logo y export. |
| `SkinsEngine/SkinInjector.swift` | ValidaciÃ³n de rutas + escritura en el contenedor con `FileReplaceService`. |
| `SkinCatalogRuntime.swift` | Parser del catÃ¡logo real, nombres en espaÃ±ol y ajuste por versiÃ³n. |
| `SkinsStudioModel.swift` | Estados (descarga/preparado/generando/inyectando/Ã©xito/error), persistencia y flujo. |
| `SkinPreviewWebView.swift` | `UIViewRepresentable` que embebe el WKWebView del motor. |
| `SkinsView.swift` | Interfaz del estudio (design system P0). |
| `SkinCatalog.swift` | CatÃ¡logo local de etiquetas en espaÃ±ol por `id` (capa de nombres). |
| `SkinTexture.swift` | GalerÃ­a de texturas (pendiente de activar en una prÃ³xima build). |

## 9. Pruebas recomendadas (dispositivo)

1. Primera apertura: descarga completa, preview 3D y catÃ¡logo visible.
2. Segunda apertura: sin descarga (usa cachÃ©) y preview en < 5 s.
3. Cambio de categorÃ­a/opciÃ³n: el personaje cambia al momento.
4. Cambio NORMALâ†”MÃX: el inventario se repuebla y el resumen muestra la versiÃ³n.
5. GENERAR con selecciÃ³n por defecto: 1 archivo escrito + mensaje OK.
6. GENERAR con otra selecciÃ³n: el bundle cambia (tamaÃ±o/fecha en el contenedor).
7. Matar la app a mitad de descarga: al volver, retoma solo los archivos
   incompletos.
8. iOS sin soporte de contenedor: el botÃ³n muestra el motivo y no hay crash.
9. Aim/Probador/parches siguen funcionando igual tras usar Skins.

## 10. Limitaciones conocidas (MVP)

- GalerÃ­a de texturas (4) preparada pero no activada en esta build.
- `skinassets.pack`: desactivado (26 MB de iconos de la UI oculta).
- Sin botÃ³n Â«restaurar skinÂ» todavÃ­a: los `FileReplaceRecord` se guardan y
  `FileReplaceService.restore(record:)` estÃ¡ listo para una prÃ³xima versiÃ³n.
- Los nombres de opciones son los del motor; los que tienen etiqueta en
  `SkinCatalog.swift` se muestran en espaÃ±ol.
