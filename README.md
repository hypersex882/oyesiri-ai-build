# OYE SIRI · App iOS (P0)

**Código fuente de la app nativa** que sustituye la interfaz de 3106 conservando su lógica. Marca nueva **OYE SIRI**, acento rojo, 5 pestañas (Funciones · Archivos · Parches · Fondos · Ajustes).
**Estado:** P0 — esqueleto + design system + pantallas con **datos mock**. Sin conexión todavía a los motores de 3106 (P1).

> Este proyecto **no se puede compilar en Windows**: el SDK de iOS solo existe en macOS. El bucle de trabajo es: editar aquí → subir a GitHub → **GitHub Actions `macos-15`** compila y genera una **IPA unsigned** → firmar en el iPhone con ESign/Feather/GBox.
>
> **Entregable final:** `.ipa` **SIN FIRMAR** (para ESign/GBox). Guías: [`docs/COMPILAR-IPA.md`](docs/COMPILAR-IPA.md) · [`docs/FIRMA-ESIGN-GBOX.md`](docs/FIRMA-ESIGN-GBOX.md).

---

## Estructura

```
app-ios/
├─ project.yml                 # XcodeGen (fuente de verdad; el .xcodeproj se genera en macOS/CI)
├─ Sources/
│  ├─ App/                     # @main, raíz, shell de pestañas, estado, entorno (protocolos + mocks)
│  ├─ DesignSystem/            # tokens, fondos, logo, componentes reutilizables
│  ├─ Core/                    # modelos, datos mock, servicios mock, formateo
│  └─ Features/                # Login, Home, Files, Patches, Wallpapers, Settings, Sheets
├─ Resources/                  # Assets.xcassets (icono + accent color)
├─ .github/workflows/          # CI: compila y empaqueta la IPA unsigned
└─ VALIDACION.md               # autochequeo del código (sin compilador local)
```

---

## Cómo construir la IPA

> El workflow compila, verifica que la IPA va **sin firmar**, calcula su SHA-256 y la sube como artefacto. Con un tag `v*` además publica un **Release** con la `.ipa` como descarga directa (ideal para ESign/GBox). Detalle: [`docs/COMPILAR-IPA.md`](docs/COMPILAR-IPA.md) y [`docs/FIRMA-ESIGN-GBOX.md`](docs/FIRMA-ESIGN-GBOX.md).
>
> **Capturas automáticas de la app** (simulador iOS en GitHub Actions): [`docs/CAPTURAS-SIMULADOR.md`](docs/CAPTURAS-SIMULADOR.md).

### A) GitHub Actions (recomendado; no necesitas Mac)

1. Crea un repo en GitHub (privado o público) y sube **el contenido de esta carpeta** como raíz del repo.
2. El workflow `Build unsigned IPA` se ejecuta solo al hacer push a `main` (o a mano desde *Actions → Run workflow*).
3. Descarga el artefacto `oyesiri-unsigned-ipa` y firma la IPA con ESign/Feather/Scarlet en el iPhone.
4. Para iOS 26.7+/27, el certificado debe llevar **App Groups** o el motor de contenedores no funcionará (ver `analisis/05-PLAN-BUILD-RIESGOS.md` en el workspace).

### B) Mac con Xcode (alternativa)

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OyeSiri.xcodeproj -scheme OyeSiri -configuration Release -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
```

---

## Qué hay implementado (P0)

- **Design system**: tokens dark/light (`Tokens.swift`), fondos con glow, marca OYE SIRI dibujada en SwiftUI, componentes (tarjetas glass, hero, píldoras, botones, filas, toggles, buscador, tab bar flotante, hojas, toasts, skeletons).
- **Login** de licencia con estados simulados (verificando / sin conexión / inválida / caducada / éxito + modo demo + comprar).
- **5 pestañas** navegables: Funciones, Archivos, Parches, Fondos, Ajustes; hojas globales (logs, búsqueda, backup, gestalt, actualización, diagnóstico, acerca, licencia, compra, riesgo).
- **Flujos simulados**: aplicar/restaurar parche con progreso y log, escanear/limpiar caché, importar una foto real con `PhotosPicker` y previsualizarla, backups mock, tema claro/oscuro/sistema.
- **Protocolos de integración** (`AppEnvironment`): `ContainerAccessing`, `PatchEngine`, `CleanerEngine`, `BackupEngine`, `WallpaperEngine`, `GestaltEngine`, `LicenseServicing`, `UpdateServicing` — `MockEnvironment` los implementa; `LiveEnvironment` queda como stub documentado para conectar la lógica real de 3106 en P1.

## Qué NO hay (a propósito)

- Nada de exploits, permiso de sandbox ni escrituras reales en contenedores: todo es mock.
- Sin red (ni licencias ni repos ni actualización real).
- Sin i18n completa (textos ES; EN en P1).
- Sin App Group ni firma: eso se configura al firmar la IPA.

---

## Siguiente fase (P1)

1. Copiar los helpers reutilizables de 3106 a `Sources/Logic/` (78 directos + 11 adaptables) detrás de los protocolos de `AppEnvironment` (`analisis/01c-SERVICIOS.md`).
2. Sustituir `MockEnvironment` por `LiveEnvironment` en producción; dejar el mock para previews/CI.
3. Login real contra `hypersexresellers.com` (o el servidor que se decida) reutilizando `LicenseGate` como lógica.
4. App Group + motor `worse_query` según la matriz de iOS (`05-PLAN-BUILD-RIESGOS.md`).

**Plan detallado:** [`docs/P1-INTEGRACION.md`](docs/P1-INTEGRACION.md) · **Manifiesto de los 133 servicios de 3106:** [`docs/P1-MANIFIESTO-SERVICIOS.md`](docs/P1-MANIFIESTO-SERVICIOS.md).

## Avisos

- La base de lógica 3106 es **GPL-3.0** (derivada de 3105 y otros proyectos GPL): antes de distribuir hay que cerrar la decisión legal (cumplir GPL o reimplementar). Ver `analisis/06-PREGUNTAS-DECISION.md` (D5).
- No se incluyen assets de Free Fire ni de la app de referencia; el arte de marca es propio.
- Sin App Store (sideloading únicamente).
