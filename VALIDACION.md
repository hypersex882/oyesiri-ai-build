
# VALIDACIÓN · P0 nativo «OYE SIRI»

**Proyecto:** 3106 · nueva interfaz desde 0 · fase **P0 (esqueleto nativo)**
**Fecha:** 2026-11-27
**Alcance:** `Sources/` completo (código SwiftUI) + este documento. `project.yml`, workflow de CI, `Resources/` y `README.md` los aporta el Lead y **no se han modificado**.
**Compilador local:** no existe en Windows. La validación es **estática** (balance, imports, patrones de riesgo, cobertura de tipos); la compilación real ocurre en GitHub Actions (`macos-15`).

---

## 1. Resumen

| Métrica | Valor |
|---|---|
| Archivos Swift | 54 |
| Líneas totales | 5511 |
| Bytes totales | 191943 |
| Archivos > 450 líneas | 0 |
| Desbalances de `()` `{}` `[]` | 0 |
| Tipos/extensiones declarados | 113 |
| Imports externos | Ninguno (solo SwiftUI, Foundation, PhotosUI, UIKit, Combine vía SwiftUI) |
| Dependencias / paquetes | Ninguno |
| Código ObjC | Ninguno |
| `#Preview` | Ninguno |
| `@Observable` | Ninguno (solo `ObservableObject` / `@StateObject` / `@EnvironmentObject`) |
| Cadenas prohibidas (HyperSex/MOON/Free Fire) | Ninguna |
| URLs externas en el código | 3 (texto de repos mock; no se cargan) |
| TODO/FIXME | 0 |

### Desglose por carpeta

| Carpeta | Archivos | Líneas |
|---|---:|---:|
| `Sources/App/` | 8 | 990 |
| `Sources/Core/` | 4 | 838 |
| `Sources/DesignSystem/` | 22 | 944 |
| `Sources/Features/` | 20 | 2739 |

---

## 2. Inventario de archivos

| Archivo | Líneas | Bytes | Balance `()` `{}` `[]` | Imports |
|---|---:|---:|---|---|
| `App/AppEnvironment.swift` | 176 | 5234 | `+0 +0 +0` | Foundation |
| `App/AppShell.swift` | 64 | 1970 | `+0 +0 +0` | SwiftUI |
| `App/AppState+Flows.swift` | 272 | 10443 | `+0 +0 +0` | Foundation, UIKit |
| `App/AppState.swift` | 385 | 13013 | `+0 +0 +0` | Foundation, SwiftUI, UIKit |
| `App/AppTab.swift` | 43 | 1056 | `+0 +0 +0` | Foundation |
| `App/OyeSiriApp.swift` | 14 | 246 | `+0 +0 +0` | SwiftUI |
| `App/Preferences.swift` | 13 | 530 | `+0 +0 +0` | SwiftUI |
| `App/RootView.swift` | 23 | 672 | `+0 +0 +0` | SwiftUI |
| `Core/Formatting.swift` | 67 | 2195 | `+0 +0 +0` | Foundation |
| `Core/MockData.swift` | 293 | 11569 | `+0 +0 +0` | Foundation |
| `Core/MockServices.swift` | 115 | 2985 | `+0 +0 +0` | Foundation |
| `Core/Models.swift` | 363 | 7487 | `+0 +0 +0` | Foundation, SwiftUI |
| `DesignSystem/Backgrounds.swift` | 32 | 835 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/EmptyState.swift` | 43 | 1552 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/FloatingTabBar.swift` | 52 | 1873 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/GlassCard.swift` | 31 | 932 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/HeroCard.swift` | 25 | 760 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/ListRow.swift` | 61 | 1916 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/MetricTile.swift` | 36 | 1180 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/PrimaryButton.swift` | 43 | 1472 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/ProgressBar.swift` | 30 | 908 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/ScreenHeader.swift` | 42 | 1279 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/SearchField.swift` | 41 | 1474 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/SecondaryButton.swift` | 42 | 1381 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/SectionLabel.swift` | 21 | 630 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/SheetShell.swift` | 57 | 1782 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/SkeletonShimmer.swift` | 21 | 727 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/StatusPill.swift` | 56 | 1534 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/ToastPill.swift` | 25 | 835 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/ToggleRow.swift` | 26 | 734 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Components/WallpaperArtwork.swift` | 32 | 998 | `+0 +0 +0` | SwiftUI, UIKit |
| `DesignSystem/Components/WarningBanner.swift` | 26 | 924 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Logo.swift` | 63 | 1945 | `+0 +0 +0` | SwiftUI |
| `DesignSystem/Tokens.swift` | 139 | 5231 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Files/FileActionsSheet.swift` | 78 | 3113 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Files/FilesView.swift` | 289 | 10720 | `+0 +0 +0` | SwiftUI |
| `Features/Home/HomeView.swift` | 373 | 14281 | `+0 +0 +0` | SwiftUI |
| `Features/Login/LoginView.swift` | 302 | 10705 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Patches/PatchDetailSheet.swift` | 114 | 4754 | `+0 +0 +0` | Foundation, SwiftUI |
| `Features/Patches/PatchesView.swift` | 202 | 7946 | `+0 +0 +0` | SwiftUI |
| `Features/Settings/SettingsView.swift` | 362 | 13858 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Sheets/AboutSheet.swift` | 56 | 1941 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/BackupSheet.swift` | 109 | 4667 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/BuySheet.swift` | 42 | 1799 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Sheets/DiagnosticsSheet.swift` | 62 | 2534 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Sheets/GestaltSheet.swift` | 45 | 1586 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/LicenseSheet.swift` | 81 | 3009 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/LogsSheet.swift` | 88 | 2997 | `+0 +0 +0` | SwiftUI, UIKit |
| `Features/Sheets/RiskSheet.swift` | 28 | 856 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/SearchSheet.swift` | 98 | 4007 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/SheetHost.swift` | 56 | 1383 | `+0 +0 +0` | SwiftUI |
| `Features/Sheets/UpdateSheet.swift` | 87 | 3254 | `+0 +0 +0` | SwiftUI |
| `Features/Wallpapers/WallpaperDetailSheet.swift` | 87 | 3490 | `+0 +0 +0` | Foundation, SwiftUI |
| `Features/Wallpapers/WallpapersView.swift` | 180 | 6741 | `+0 +0 +0` | Foundation, SwiftUI, PhotosUI, UIKit |

---

## 3. Arquitectura entregada

```
Sources/
├── App/                      # entrada, shell, estado, entorno, tabs, preferencias
│   ├── OyeSiriApp.swift      # @main + AppState inyectado
│   ├── RootView.swift        # gate login → AppShell (preferredColorScheme)
│   ├── AppShell.swift        # NavigationStack por pestaña + tab bar flotante + toast + sheet
│   ├── AppState.swift        # ObservableObject: sesión, licencia mock, tema, idioma, datos
│   ├── AppState+Flows.swift  # flujos simulados (parches, caché, fondos, backups, update, reset)
│   ├── AppEnvironment.swift  # 8 protocolos + MockEnvironment + LiveEnvironment (stubs)
│   ├── AppTab.swift          # enum de 5 pestañas
│   └── Preferences.swift     # único sitio con @AppStorage (tema e idioma)
├── DesignSystem/
│   ├── Tokens.swift          # colores dinámicos claro/oscuro, tipografía, radios, medidas
│   ├── Backgrounds.swift     # fondo casi negro con doble glow rojo
│   ├── Logo.swift            # baldosa + barras + wordmark OYE SIRI en SwiftUI
│   └── Components/           # 19 componentes reutilizables (ver §4)
├── Core/
│   ├── Models.swift          # tipos de dominio + AppSheet / Toast / ThemeMode / AppLanguage
│   ├── MockData.swift        # datos de ejemplo (apps, archivos, parches, fondos, caché...)
│   ├── MockServices.swift    # implementación mock de los 8 protocolos
│   └── Formatting.swift      # bytes, fechas y porcentajes en español
└── Features/
    ├── Login/                # LoginView (pantalla completa con estados)
    ├── Home/                 # HomeView (Funciones)
    ├── Files/                # FilesView + FileActionsSheet
    ├── Patches/              # PatchesView + PatchDetailSheet
    ├── Wallpapers/           # WallpapersView + WallpaperDetailSheet + PhotosPicker
    ├── Settings/             # SettingsView
    └── Sheets/               # SheetHost + 10 hojas globales
```

## 4. Componentes de diseño (19)

`GlassCard`, `HeroCard`, `SectionLabel`, `StatusPill` (+`PillKind`), `PrimaryButton`, `SecondaryButton`, `MetricTile`, `ListRow`, `ToggleRow`, `SearchField`, `FloatingTabBar`, `SheetShell`, `ToastPill`, `EmptyState`, `WarningBanner`, `SkeletonShimmer`, `ProgressBar`, `ScreenHeader`, `WallpaperArtwork`.

Tokens principales (coherentes con `analisis/02b-DESIGN-TOKENS.json` del prototipo HTML):
- fondo `#07050A` (claro `#F4F1F6`), superficie glass blanca 5,5 %, borde blanco 10 %, radios 18 / 12.
- acento `#E11D2E`, highlight `#FF4D5E`, profundo `#8E0F1E`; éxito `#3DDB96`, aviso `#F2B545`, peligro `#FF4D5E`.
- micro-etiquetas MAYÚSCULAS con `kerning` + barra roja de 3 px; tab bar flotante con material y borde; hero con borde degradado; tipografía por estilos del sistema (Dynamic Type).

## 5. Pantallas y flujos cubiertos

| Pantalla | Estado | Qué incluye |
|---|---|---|
| Login | ✅ | marca, campo de clave, pegar (`UIPasteboard`), estados verificando / sin conexión / inválida / caducada / éxito, aviso contextual, comprar clave, modo demo, chips de prueba, footer legal |
| Funciones | ✅ | hero de marca, tarjeta de acceso con píldora y botones, 6 accesos rápidos, 4 métricas (espacio, iOS, backend, App Group), caché con progreso, actividad reciente, banner de actualización |
| Archivos | ✅ | lista de apps con tamaño, buscador, navegación a carpetas y archivos (2 niveles), carga con skeletons y estado vacío, hoja de acciones con info/ruta/copiar/exportar/eliminar con confirmación |
| Parches | ✅ | filtros Todos/Guardados/Aplicados, tarjetas con nº de reglas y estado, detalle con reglas y directorio base, aplicar/restaurar con hoja de riesgo + progreso + log, importar simulado, estado vacío |
| Fondos | ✅ | grid 2 columnas con previews abstractas propias, importación real con `PhotosPicker` (UIImage + Data), detalle a pantalla completa, instalar/restaurar simulado, restaurar todos |
| Ajustes | ✅ | cuenta/licencia, tema Oscuro/Claro/Sistema, idioma ES/EN, actualización, diagnóstico (backend/App Group/iOS/motor + copiar informe), registros, backups, restaurar demo, cerrar sesión con confirmación, acerca de |
| Hojas globales | ✅ | Logs, Búsqueda de repositorio, Backup (con pasos), Gestalt (4 toggles), Actualización, Diagnóstico, Acerca de, Licencia, Compra, Riesgo |

Mapa de hojas (`AppSheet`): **13 casos** → about, backup, buy, diagnostics, fileActions, gestalt, license, logs, patchDetail, risk, search, update, wallpaperDetail.
Pestañas (`AppTab`): **5** → files, home, patches, settings, wallpapers.

## 6. Qué es real y qué es mock

- **Real en P0:** toda la interfaz, navegación, estado en memoria, tema claro/oscuro, hojas, progresos simulados con temporizadores, importación real de una foto a la sesión y portapapeles.
- **Mock (sin red ni escrituras):** licencia (validación por patrón de clave y temporizador), parches, caché, fondos instalados, backups, repositorios, gestalt, actualización y diagnósticos. Los datos vienen de `MockData` y viven en memoria (solo tema e idioma se persisten).
- **Protocolos para P1:** `BackupEngine`, `CleanerEngine`, `ContainerAccessing`, `GestaltEngine`, `LicenseServicing`, `PatchEngine`, `UpdateServicing`, `WallpaperEngine`.
  - Implementación mock: `MockBackupEngine`, `MockCleanerEngine`, `MockContainerAccess`, `MockGestaltEngine`, `MockLicenseService`, `MockPatchEngine`, `MockUpdateService`, `MockWallpaperEngine`.
  - Stubs de producción: `LiveBackupEngine`, `LiveCleanerEngine`, `LiveContainerAccess`, `LiveGestaltEngine`, `LiveLicenseService`, `LivePatchEngine`, `LiveUpdateService`, `LiveWallpaperEngine` — todos lanzan `NotImplementedError` documentado.

## 7. Autochequeo sin compilador

Script Python (ejecutado sobre `Sources/`):
1. **Balance de llaves/paréntesis/corchetes** ignorando comentarios, cadenas y literales multilínea. Resultado: **0 archivos con desbalance** (todos `+0 +0 +0`).
2. **Tamaño:** 0 archivos superan 450 líneas; el mayor es `App/AppState.swift` (385 líneas).
3. **Imports coherentes:** los archivos que usan `UIImage`/`UIPasteboard`/`UIColor` importan UIKit; los que usan `PhotosPicker`/`PhotosPickerItem` importan PhotosUI; los tipos están centralizados en `Core`.
4. **APIs conservadoras:** sin `@Observable`, `#Preview`, macros, paquetes ni ObjC. Se usan APIs estables de iOS 17 (`NavigationStack`, `safeAreaInset`, `presentationDetents`, `PhotosPicker`, `onChange` de 2 parámetros).
5. **Cadenas prohibidas:** Ninguna.
6. **Cobertura de tipos:** las 6 pantallas y 13 hojas existen y están declaradas; faltantes: ninguna.

## 8. Riesgos y límites

1. **No compilado en local.** No hay Xcode/Swift en Windows: el primer build del CI es la validación real. Puntos a vigilar si falla:
   - `PhotosPicker` + `Task { await MainActor.run ... }` (posibles warnings de concurrencia en Swift 5.9, no errores esperados).
   - Anidación de result builders en Home/Settings; ya están divididas en subvistas, pero si el compilador tarda, dividir más.
   - `Set<PresentationDetent>` y `.presentationDetents(_:)` requieren iOS 16+ (target 17: OK).
2. **Sin verificación visual:** el diseño replica tokens y jerarquía del prototipo HTML; el pulido en pantallas pequeñas y Dynamic Type grande se valida en dispositivo.
3. **iPad:** el target incluye iPad, pero el layout está pensado para iPhone; sin adaptación específica en P0.
4. **Dynamic Type:** la mayoría usa estilos del sistema; algunos tamaños fijos (9-11 pt) no escalan.
5. **Persistencia:** solo tema e idioma. Sesión, licencia y datos son de memoria: al reiniciar se vuelve al login (a propósito en P0).
6. **P1 pendiente:** sustituir `MockEnvironment` por `LiveEnvironment` (lógica real, App Group, red de licencias, formatos de paquete).
7. **Legal:** la base de lógica 3106 es GPL-3.0 (ver `analisis/05-PLAN-BUILD-RIESGOS.md`); esta UI es nueva y no copia código SwiftUI de `dist/fuente-ui`.

## 9. Cómo compilar (CI del Lead)

1. Subir el contenido de `app-ios/` como raíz del repo GitHub.
2. `Actions → Build unsigned IPA → Run workflow` (o push a `main`).
3. Descargar el artefacto `oyesiri-unsigned-ipa` y firmar con ESign/Feather.
4. Si el build falla, el log dará archivo y línea exactos.

## 10. Checklist de revisión

- [ ] Compila en `macos-15` sin errores (warnings aceptables).
- [ ] Login → demo → Funciones; las 5 pestañas navegan.
- [ ] Aplicar un parche muestra hoja de riesgo, progreso y log.
- [ ] Escanear/liberar caché actualiza la cifra.
- [ ] Importar una foto real la añade a Fondos y abre el detalle.
- [ ] Tema claro/oscuro e idioma cambian desde Ajustes.
- [ ] Cerrar sesión y restaurar demo vuelven al login.
- [ ] Comprobar safe areas en iPhone con isla dinámica y en iPad.
