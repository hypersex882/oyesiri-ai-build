# JARVIS 0.10.0 (build 97)

- **Nueva pestaña Skins funcional**: estudio con el motor web original
  (three.js) dentro de un `WKWebView`, servido por un HTTP local en
  `127.0.0.1`. Preview 3D real del personaje (Alok) sincronizado con la
  selección de ropa.
- **Descarga del motor en runtime** (≈ 63,5 MB la primera vez, incluido
  `skinassets.pack` con las texturas WebP de la preview, con progreso) y
  caché en `Application Support/JARVIS/SkinsEngine`; no se empaqueta ningún
  asset grande en el IPA (el `.ipa` crece solo el código, unos pocos KB más).
- **Catálogo real por categorías** (Cabello, Camiseta, Pantalón, Zapatos,
  Máscara, Cara, Acción) con los 228 ítems del motor, nombres en español
  cuando existe la etiqueta local, filtrado por juego (NORMAL / MÁX) y
  selección persistente.
- **GENERAR E INYECTAR SKIN**: ejecuta el export del motor, recibe el bundle
  por el `messageHandler` `skin` y lo escribe en el contenedor de Free Fire
  (`Documents/contentcache/Optional/ios/optionalavatarres/gameassetbundles/`)
  con `FileReplaceService` (copia de seguridad del original, validación de
  rutas/symlinks y verificación SHA-256). Progreso y errores en español.
- **iOS 27 / acceso al contenedor**: si el backend del app no puede escribir
  en el contenedor (iOS no soportado, falta App Group, contenedor no
  localizado), la app lo explica con el motivo de `SupportPolicy` y no
  escribe nada; el estudio nunca hace crash.
- **ATS**: la IPA de CI incorpora `NSAllowsLocalNetworking` +
  `NSAllowsArbitraryLoadsInWebContent` para que el `WKWebView` pueda cargar el
  servidor local de Skins (se inyecta con `PlistBuddy` en el workflow y se
  verifica antes de publicar la IPA).
- `SkinCatalog.swift`, `SkinTexture.swift`, `SkinCharacterPreview.swift` y
  `SkinSelectionExporter.swift` vuelven a incluirse en el target (ya no están
  excluidos en `project.yml`); el catálogo local se usa como capa de nombres.
- Sin cambios en Aim, Probador, Holo Arma, parches ni en el motor de
  inyección existente.

Riesgos conocidos: modificar archivos del juego puede provocar baneo (usar
cuenta desechable); la primera generación tarda ~13-14 s (carga el payload de
40 MB en el motor) y las siguientes ~1 s.
