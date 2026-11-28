# Validación · build 0.2.0 (22) · pestaña «Funciones»

**Fecha:** 2026-11-28 · **Alcance:** 15 archivos nuevos (4.939 líneas) y 6 editados.
**Compilador local:** no existe en Windows. Validación **estática** + **CI Codemagic**.

## 1 · Métricas

| Métrica | Valor |
|---|---|
| Archivos Swift totales | 109 |
| Líneas Swift totales | 19.654 |
| Archivos nuevos | 15 (4.939 líneas) |
| Desbalances `()` `{}` `[]` | 0 |
| Tipos top-level duplicados | 0 |
| `TODO`/`FIXME`/`#Preview` | 0 |
| Vistas del hub sin declarar | 0 |
| APIs del motor inexistentes en las vistas | 0 |

Desglose de los archivos nuevos:

| Archivo | Líneas |
|---|---:|
| `Sources/Funciones/FuncionesEngine.swift` | 1.092 |
| `Sources/Funciones/ArchivosView.swift` | 412 |
| `Sources/Funciones/BackupCenterView.swift` | 404 |
| `Sources/Funciones/PaquetesView.swift` | 379 |
| `Sources/Funciones/WiFiView.swift` | 371 |
| `Sources/Funciones/ShareServer.swift` | 322 |
| `Sources/Funciones/InspectorArchivoView.swift` | 308 |
| `Sources/Funciones/DiagnosticoView.swift` | 275 |
| `Sources/Funciones/FuncionesHubView.swift` | 259 |
| `Sources/Funciones/LimpiadorView.swift` | 250 |
| `Sources/Funciones/DispositivoView.swift` | 234 |
| `Sources/Funciones/FuncionesModels.swift` | 168 |
| `Sources/Engine/SupportPolicy.swift` | 162 |
| `Sources/Funciones/RegistroView.swift` | 155 |
| `Sources/Funciones/CreditosView.swift` | 148 |

## 2 · Comprobaciones realizadas

1. **Balance de delimitadores** por archivo ignorando cadenas y comentarios (anidados): 0 errores.
2. **Duplicados top-level** de `struct`/`enum`/`class`/`protocol` en todo `Sources`: 0.
3. **Referencias cruzadas**: cada `engine.*` usado por las vistas existe en `FuncionesEngine.swift`;
   cada `state.*` existe en `AppState`; `SupportPolicy.*`, `ExploitSupport.*`, `FuncionesDevice.*`,
   `FuncionesCredits.*`, `Formatting.*`, `AppVersion.*` verificados por grep.
4. **Componentes del design system**: firmas de init comprobadas contra sus declaraciones
   (`ScreenHeader`, `SectionLabel`, `StatusPill(text:kind:)`, `PrimaryButton`, `SecondaryButton`,
   `WarningBanner`, `EmptyState`, `ProgressBar`, `MetricTile`, `ToggleRow`, `GlassCard`,
   `SearchField`, `SheetShell`, `glassCardBackground`).
5. **SwiftUI iOS 17**: `.alert`, `.confirmationDialog`, `.sheet(item:)`, `.fileImporter`,
   `.onChange`, `.task`, `.navigationTitle`, `.toolbar(.visible, for: .navigationBar)`.
6. **Revisión independiente de compilación** (`REVISION-COMPILACION.md`): 2 bloqueantes
   detectados y corregidos (ViewBuilder > 10 hijos en `FuncionesHubView` y `DiagnosticoView`);
   0 probables; avisos de concurrencia no bloqueantes en Swift 5.9.
7. **Compilación real**: Codemagic (`codemagic.yaml`, workflow `ios-unsigned`) — se anota el
   resultado en `CAMBIOS-0.2.0.md` cuando el build termine.

## 3 · Límites

- La validación estática no sustituye al type-check de Xcode; el CI es la única comprobación real.
- El comportamiento en dispositivo (MCM, worse_query, copias reales, servidor Wi-Fi) solo se puede
  verificar instalando la IPA firmada con un certificado con App Group en iOS 26.7+/27.x.
