# P1 · Plan de conexión de la lógica real de 3106 a «OYE SIRI»

**Fecha:** 2026-11-27 · **Estado:** plan listo para ejecutar cuando el P0 compile y el usuario apruebe el diseño.
**Base:** análisis del fuente 3106 3.2.8 (`3106-study/src/3106-main`) y su inventario (`assets/01-logica/inventario.json`).
**Manifiesto completo de servicios:** [`P1-MANIFIESTO-SERVICIOS.md`](P1-MANIFIESTO-SERVICIOS.md) (133 servicios: 78 directos, 11 adaptar, 22 referencia, 22 no reutilizables; ~32.400 LOC).

---

## 0. Regla de oro

> La UI de OYE SIRI **no llama nunca directamente** a archivos de 3106.
> Llama a los **protocolos** de `Sources/App/AppEnvironment.swift`. En P0 los implementa `MockEnvironment`; en P1 los implementará `LiveEnvironment`, que envuelve los servicios copiados/adaptados.

Eso permite:
- mantener la UI y el diseño desacoplados (puedes cambiar la UI sin tocar motores),
- probar pantallas con mocks (CI/previews) sin dispositivo,
- cambiar el backend de acceso (kernel / bad_query / worse_query) sin tocar vistas.

---

## 1. Gate previo: licencia (decisión D5 del dossier)

Antes de copiar una sola línea de 3106 hay que decidir:

| Opción | Qué implica | Recomendación |
|---|---|---|
| **Cumplir GPL-3.0** | Repo público con fuentes, `LICENSE` + `NOTICE.md`, aviso de modificaciones. Los clientes pueden redistribuir el código. | Válido si el negocio se apoya en servicio/soporte/firma |
| **Reimplementar** | Copiar solo comportamiento, no código GPL; reescribir motores por especificación | Necesario si el producto debe ser propietario (más trabajo) |
| **Uso personal** | Sin distribuir | No aplica al plan actual (se vende/firma) |

**Bloqueante:** no se ejecuta P1.1 sin esta decisión. Las fases P1.0 (estructura) y P1.5 (licencia/update propios) no copian código GPL.

---

## 2. Mapa protocolo → lógica real

| Protocolo de la app | Servicios de 3106 (destino en `Sources/Logic/<Dominio>/`) | Cambios necesarios |
|---|---|---|
| `ContainerAccessing` (`loadContainers`) | `SandboxAccess`, `ContainerStore`, `ContainerBrowserLogic`, `ContainerIdentityResolver`, `FileBrowserMetadata`, `LaunchServicesStore`, `Pathleak*`, `ContainerSizeMeter`, `ScanCoordinator` (adaptar) | Sustituir `log()` global por `AppLog`; convertir `InstalledApp`/`FileEntry` a los modelos `AppContainer`/`AppFolder`/`FileItem`; exponer errores tipados |
| `PatchEngine` (`loadPatches/apply/restore`) | `PatchPackageCodec`, `PatchTransaction`, `PatchProjectStore`, `PatchPathValidator`, `DevicePatchService`, `PatchWorkspaceService`, `FileReplaceService` | Fachada nueva: la UI usa `PatchProject` propio; el motor trabaja con `Metadata`/payload de 3106; mantener journal y backups obligatorios |
| `CleanerEngine` (`scan/clean`) | `CleanerCatalog`, `CleanerSafetyPolicy`, `CleanerMeasureCache`, `CleanerHistory`, `ScanCoordinator` (adaptar), `CacheCleaner` lógica | Mismos grupos de caché; delegar progreso a `AppState.cacheProgress`; mantener blacklist de 16 rutas y verificación (dev,ino) |
| `BackupEngine` (`loadBackups/createBackup`) | `BackupCenter`, `FullBackupService`, `AppSaveBackupService`, `BackupMetadataPolicy`, `MigrationConfigBackupService` | Convertir `BackupRecord`/manifiestos; mantener SHA-256 y restauración verificada; decidir si se conserva `.3106fullbackup` (compatibilidad) |
| `WallpaperEngine` | `WallpaperLabService`, `WallpaperLabModels`, `WallpaperInstaller` (referencia), `ZIPArchive*`, `WallpaperZip` | Requiere `PhotosUI` + escritura en contenedor PosterBoard; `WallpaperArtwork` propio para previews; validar límites (20 MB/16 archivos) |
| `GestaltEngine` | `MobileGestaltService` (referencia), `MGCacheLayout`, `GestaltPresets`, `GestaltKeys`, `GestaltRegionService`, `RegionTargets`, `GestaltPlistMerge`, `GestaltBaselineStore`, `GestaltEditPolicy` | Alta dependencia de versión iOS; escribir solo claves existentes; presets de 3106 → array `GestaltSetting`; confirmaciones de riesgo en UI |
| `LicenseServicing` | `LicenseGate` (no reutilizable pero sí su lógica HTTP) | Reescribir el cliente para el backend propio (o mantener `hypersexresellers.com`); estados → `LicenseStep`; almacenar sesión en `Preferences`/Keychain |
| `UpdateServicing` | `AppUpdateChecker`, `AppVersionComparison` (adaptar) | Apuntar a `version.json`/Releases propios, no a `QuinnTang74/3106`; sin telemetría |
| *(nuevos, sin protocolo aún)* | `WiFiShare*`, `Migration*`, `KeypadTheme*`, `NotificationSound*`, `LaunchArtwork*`, `SupervisedMode*`, `SystemSettings*`, `Repository*` (AltStore), `Respring` | Decidir alcance P2; cada uno necesita protocolo propio y pantalla si se incluye |

Los archivos `exploit/` y `kexploit/` **no se copian a `Sources/Logic`** hasta que: (a) se cierre GPL, (b) se decida soportar iOS 17/18, (c) exista un bridge ObjC probado en dispositivo. En P1 se mantiene el motor **solo sobre 26.0–27.2** (`bad_query`/`worse_query`) si el perfil lleva App Group.

---

## 3. Estructura de la capa lógica en la app

```
Sources/
├─ App/
│  ├─ AppEnvironment.swift      # protocolos + AppEnvironment.live/.mock  (YA EXISTE)
│  └─ ...
├─ Logic/                        # NUEVO en P1 (hoy vacío)
│  ├─ Bridge/                   # bridging header, C/ObjC (solo si GPL + iOS 17/18)
│  ├─ Containers/               # ContainerStore, SandboxAccess, LaunchServices...
│  ├─ Files/                    # FileManagerService, ZIP, SQLite, hashing
│  ├─ Patches/                  # codec, transacción, validadores
│  ├─ Cache/                    # limpiador y políticas
│  ├─ Backups/                  # backup center y manifiestos
│  ├─ Wallpapers/               # lab y ZIP PosterBoard
│  ├─ Gestalt/                  # servicio, presets, región
│  ├─ Repository/               # fuentes AltStore + red
│  ├─ Updates/                  # checker propio
│  └─ System/                   # AppInfo, CPU, políticas de soporte
└─ Features/                    # UI (no cambia de estructura)
```

`project.yml` ya incluye `Sources/` completo: al crear `Sources/Logic/` se compila sin tocar el proyecto. **Ojo:** los `.m`/`.c` requieren añadir `OTHER_CFLAGS`/bridging header en `project.yml` y un target/test en Xcode Settings; se hará en el mismo PR que introduzca los motores.

---

## 4. Secuencia de integración (P1.0 → P1.5)

| Fase | Qué se hace | Validación | [EST.] |
|---|---|---|---|
| **P1.0 · Andamiaje** | Crear `Sources/Logic/{Containers,Files,Patches,...}`; mover/copiar solo modelos puros y utilidades sin efectos (Formatting, hashing, ZIP reader); `AppEnvironment.live` deja de lanzar y delega en adaptadores con `// TODO` explícitos | Compila en CI; tests de modelos | 1–2 días |
| **P1.1 · Archivos** | `ContainerAccessing` real: `SandboxAccess.prepare()`, lista de apps, navegación 2 niveles, tamaño, errores de permisos | En iPhone: ver apps y archivos propios; sin acceso → mensaje claro (no crash) | 3–5 días |
| **P1.2 · Limpieza + backups** | `CleanerEngine` + `BackupEngine`: escaneo/análisis de caché, limpieza con confirmación, copia `.3106fullbackup`/`.3106save` propia, restore verificado | iPhone: limpiar sin tocar datos de usuario; backup/restore íntegro (SHA-256) | 4–6 días |
| **P1.3 · Parches** | `PatchEngine`: importar `.3106`/`.3105`, listar, aplicar con journal, restaurar, historial | iPhone con paquete de prueba: aplicar/restaurar y verificar contenedor limpio | 5–8 días |
| **P1.4 · Fondos + Gestalt** | `WallpaperEngine` y `GestaltEngine`; import de imágenes; presets y región | iPhone: instalar/quitar fondo, leer/escribir claves soportadas | 5–8 días |
| **P1.5 · Licencia + update** | Servicio de licencia real (mismo backend o nuevo) + `version.json` propio; estados de red/error | Login real, sesión persistida, aviso de actualización propio | 2–4 días |
| **P1.6 · Endurecer** | Tests de políticas portados de `Tests/main.swift`; diagnóstico App Group/backend; modo degradado | Suite en CI + prueba en iOS 26/27 | 3–5 días |

Estimación total: **~30–38 días de un dev senior** [ESTIMACIÓN], condicionada a GPL y a la firma con App Group.

---

## 5. Cambios de configuración (fuera de Swift)

### `project.yml`
- [ ] Añadir `OTHER_CFLAGS: "-fmodules"` si entra ObjC y `SWIFT_OBJC_BRIDGING_HEADER` apuntando a `Sources/Logic/Bridge/OyeSiri-Bridging-Header.h`.
- [ ] Añadir `INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents` (ya está), URL schemes y document types de `.3106`/`.3105`/`.3106cfg`.
- [ ] Añadir `INFOPLIST_KEY_UIFileSharingEnabled` y `LSSupportsOpeningDocumentsInPlace` (necesarios para importar paquetes).
- [ ] Si se soporta WiFi share: `NSLocalNetworkUsageDescription` + Bonjour services.
- [ ] Si se soporta iOS 17/18: `OTHER_LDFLAGS` y fuentes del kernel chain.

### Entitlements / firma
- [ ] App Group real en el perfil (obligatorio `worse_query` en iOS 26.7+/27).
- [ ] `com.apple.security.application-groups` en `OyeSiri.entitlements` como placeholder documentado.
- [ ] Probar gate **G2** antes de P1.1 (diagnóstico que muestre el App Group en runtime).

### Código de arranque
- [ ] `AppState.init`: cambiar `AppEnvironment.mock` por `.live` condicionado a `#if DEBUG`/flag de previews.
- [ ] `app-ios/README.md`: documentar `--live`/`--mock`.
- [ ] Mini pantalla de diagnóstico (ya está en Ajustes) con backend, App Group, iOS, build.

---

## 6. Pruebas y CI

1. **Tests unitarios puros** (sin dispositivo): políticas de rutas, validadores del codec `.3106`, hashing, manifiestos, comparador de versiones. Añadir target `OyeSiriTests` en `project.yml` y ejecutar en el workflow (`xcodebuild test -destination 'platform=iOS Simulator,name=iPhone 16'`). **[coste: +1 job]**
2. **Tests de políticas de 3106**: portar la parte relevante de `Tests/main.swift` (2.092 líneas) como suite Swift; es el mejor seguro contra regresiones.
3. **Prueba en dispositivo** (manual, por fase): checklist con capturas y log; requiere cuenta/paquete de prueba.
4. **Prueba de regresión de formato**: paquetes `.3106` de muestra (sin datos de terceros) → aplicar/restaurar y verificar SHA-256 del contenedor.
5. **No probar en el juego con cuentas reales**: usar cuenta desechable y aviso explícito.

---

## 7. Riesgos específicos de P1

| Riesgo | Mitigación |
|---|---|
| **GPL** (copiar 78 helpers) | Decisión D5 antes de empezar; si es propietario, reimplementar |
| **App Group ausente** en el certificado del usuario | Gate G2 + diagnóstico visible; si falla, P1 limitado a iOS ≤ 26.6.1 |
| **APIs privadas / cambios de iOS** | Matriz de soporte visible; modo degradado; no prometer futuras versiones |
| **Corrupción de contenedores ajenos** | Journal + backup previo obligatorio + verificación de inode + rollback probado |
| **Rendimiento** (escaneos de 56 apps) | Repartir en `Task`, progreso cancelable, caché de mediciones (3106 ya lo resuelve) |
| **Privacidad** | Procesado local; no subir contenido de contenedores; sin telemetría |
| **Mantenimiento** | Congelar 3106 3.2.8 como base, runbook de build/firma y registro de parches |

---

## 8. Definición de "P1 terminado"

- [ ] `AppEnvironment.live` implementa los 8 protocolos; `MockEnvironment` sigue disponible para previews/CI.
- [ ] Archivos, limpieza, backups y parches funcionan en un iPhone real soportado (iOS 17–27.2 según backend) y degradan con mensaje claro si no hay acceso/App Group.
- [ ] Fondos y Gestalt funcionan en las versiones soportadas o muestran "no soportado" honesto.
- [ ] Login real y actualización propia funcionando; sesión persistida.
- [ ] Suite de tests en verde en CI y checklist de dispositivo firmado.
- [ ] GPL resuelto y documentado (`LICENSE`/`NOTICE.md` o reimplementación).
- [ ] Runbook de build/firma/actualización en `docs/RUNBOOK.md`.
