# P1 · Manifiesto de servicios de 3106 para la app «OYE SIRI»

**Generado:** 2026-11-27 · **Fuente:** `C:\Users\andres\Documents\deepseek-harness\default-workspace\3106-interfaz-nueva\assets\01-logica\inventario.json` (análisis del fuente 3106 3.2.8)
**Total servicios:** 133 · **Dominios:** 16

> Documento autogenerado a partir del inventario del análisis. Complementa a `P1-INTEGRACION.md`.
> Antes de copiar código a la app hay que cerrar la decisión **GPL-3.0** (ver D5 en el dossier).

## 1. Resumen por dominio

| Dominio | Total | Directo | Adaptar | Solo referencia | No reutilizable | LOC |
|---|---:|---:|---:|---:|---:|---:|
| `archivos` | 12 | 11 | 1 | 0 | 0 | 3205 |
| `backup` | 5 | 5 | 0 | 0 | 0 | 1970 |
| `contenedores` | 10 | 6 | 2 | 2 | 0 | 3364 |
| `exploit-kernel` | 16 | 1 | 0 | 4 | 0 | 3355 |
| `exploit-sandbox` | 8 | 0 | 0 | 2 | 0 | 1895 |
| `gestalt` | 13 | 8 | 0 | 5 | 0 | 3130 |
| `licencia` | 1 | 0 | 0 | 0 | 0 | 164 |
| `limpiador` | 6 | 6 | 0 | 0 | 0 | 1291 |
| `migracion` | 10 | 8 | 2 | 0 | 0 | 1870 |
| `nucleo` | 16 | 13 | 2 | 1 | 0 | 1941 |
| `parches` | 10 | 8 | 2 | 0 | 0 | 3653 |
| `red` | 3 | 3 | 0 | 0 | 0 | 896 |
| `repo` | 7 | 5 | 2 | 0 | 0 | 2207 |
| `seguridad` | 4 | 0 | 0 | 0 | 0 | 242 |
| `sistema` | 9 | 4 | 0 | 5 | 0 | 1187 |
| `wallpaper` | 3 | 0 | 0 | 3 | 0 | 2015 |
| **TOTAL** | **133** | **78** | **11** | **22** | **0** | **32385** |

## 2. Servicios por dominio

### archivos (12)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/FileBrowserMetadata.swift` | directo | no | bajo | 287 | orden, resumen y favoritos |
| `ThreeOneOSSix/helpers/FileManagerService.swift` | directo | grant | ninguno | 871 | crear/renombrar/borrar/copiar/zip |
| `ThreeOneOSSix/helpers/FileOperationCoordinator.swift` | adaptar | no | medio | 80 | portapapeles interno global |
| `ThreeOneOSSix/helpers/FileReplaceService.swift` | directo | grant | ninguno | 453 | reemplazo con log/presets/rails |
| `ThreeOneOSSix/helpers/FileReplacementService.swift` | directo | no | ninguno | 186 | politica del picker |
| `ThreeOneOSSix/helpers/PermissionPolicy.swift` | directo | no | ninguno | 50 | formato octal/simbolico |
| `ThreeOneOSSix/helpers/PlistDatePolicy.swift` | directo | no | ninguno | 50 | fechas y tamano de plist |
| `ThreeOneOSSix/helpers/SQLiteIntegrityService.swift` | directo | grant | ninguno | 120 | PRAGMA quick_check |
| `ThreeOneOSSix/helpers/SQLiteSidecarPolicy.swift` | directo | no | ninguno | 29 | -wal/-shm al restaurar |
| `ThreeOneOSSix/helpers/SecureZIPArchive.swift` | directo | no | ninguno | 357 | extractor endurecido .tendies |
| `ThreeOneOSSix/helpers/ZIPArchiveExtractor.swift` | directo | no | ninguno | 352 | extraccion ZIP validada |
| `ThreeOneOSSix/helpers/ZIPArchiveWriter.swift` | directo | no | ninguno | 370 | escritura ZIP propia |

### backup (5)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/ActivityHistory.swift` | directo | no | ninguno | 143 | timeline persistida |
| `ThreeOneOSSix/helpers/AppSaveBackupService.swift` | directo | grant | ninguno | 413 | .3106save |
| `ThreeOneOSSix/helpers/BackupCenter.swift` | directo | grant | ninguno | 914 | snapshots y VerifiedFileWriter |
| `ThreeOneOSSix/helpers/BackupMetadataPolicy.swift` | directo | no | ninguno | 77 | valida manifiestos |
| `ThreeOneOSSix/helpers/FullBackupService.swift` | directo | grant | ninguno | 423 | .3106fullbackup |

### contenedores (10)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/AppIconHelper.h` | referencia | dispositivo | ninguno | 20 | cabecera de iconos privados |
| `ThreeOneOSSix/helpers/AppIconHelper.m` | referencia | dispositivo | ninguno | 374 | LSApplicationWorkspace (ObjC) |
| `ThreeOneOSSix/helpers/ContainerBrowserLogic.swift` | directo | no | bajo | 318 | politicas puras de catalogo |
| `ThreeOneOSSix/helpers/ContainerIdentityResolver.swift` | directo | grant | bajo | 60 | fallback de identidad |
| `ThreeOneOSSix/helpers/ContainerSizeMeter.swift` | directo | grant | ninguno | 119 | medicion presupuestada |
| `ThreeOneOSSix/helpers/ContainerStore.swift` | adaptar | grant | medio | 1361 | nucleo: catalogo, resolucion, enumeracion |
| `ThreeOneOSSix/helpers/LaunchServicesStore.swift` | directo | grant | bajo | 664 | parser CSStore bdsl de lsd |
| `ThreeOneOSSix/helpers/Pathleak.swift` | directo | exploit | ninguno | 153 | enumeracion por inodos |
| `ThreeOneOSSix/helpers/ScanCoordinator.swift` | adaptar | no | alto | 168 | estado de scans + 2 vistas |
| `ThreeOneOSSix/helpers/ScanDiagnostics.swift` | directo | no | ninguno | 127 | log de diagnostico de scan |

### exploit-kernel (16)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/kexploit/MGImageReader.h` | no-reutilizable | dispositivo | ninguno | 19 | cabecera |
| `ThreeOneOSSix/kexploit/MGImageReader.m` | no-reutilizable | dispositivo | ninguno | 156 | snapshot de libMobileGestalt |
| `ThreeOneOSSix/kexploit/kexploit_opa334.h` | no-reutilizable | exploit | ninguno | 18 | cabecera |
| `ThreeOneOSSix/kexploit/kexploit_opa334.m` | no-reutilizable | exploit | ninguno | 1064 | chain principal |
| `ThreeOneOSSix/kexploit/krw.h` | referencia | exploit | ninguno | 37 | macros PAC |
| `ThreeOneOSSix/kexploit/krw.m` | referencia | exploit | ninguno | 192 | read/write kernel tipado |
| `ThreeOneOSSix/kexploit/kutils.h` | referencia | exploit | ninguno | 30 | cabecera |
| `ThreeOneOSSix/kexploit/kutils.m` | referencia | exploit | ninguno | 232 | utilidades proc/task/thread |
| `ThreeOneOSSix/kexploit/machine_info.h` | directo | no | ninguno | 55 | constantes CPUFAMILY |
| `ThreeOneOSSix/kexploit/offsets.h` | no-reutilizable | exploit | ninguno | 92 | cabecera |
| `ThreeOneOSSix/kexploit/offsets.m` | no-reutilizable | exploit | ninguno | 986 | offsets por CPU/build |
| `ThreeOneOSSix/kexploit/sandbox_escape.h` | no-reutilizable | exploit | ninguno | 10 | cabecera |
| `ThreeOneOSSix/kexploit/sandbox_escape.m` | no-reutilizable | exploit | ninguno | 273 | parche ucred/sandbox_ext_set |
| `ThreeOneOSSix/kexploit/vnode.h` | no-reutilizable | exploit | ninguno | 18 | cabecera |
| `ThreeOneOSSix/kexploit/vnode.m` | no-reutilizable | exploit | ninguno | 158 | redireccion de vnodes |
| `ThreeOneOSSix/kexploit/xpaci.h` | no-reutilizable | exploit | ninguno | 15 | xpaci (naked asm) |

### exploit-sandbox (8)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/exploit/bad_query.c` | no-reutilizable | dispositivo | ninguno | 173 | grant via container_query |
| `ThreeOneOSSix/exploit/bad_query.h` | no-reutilizable | dispositivo | ninguno | 12 | cabecera |
| `ThreeOneOSSix/exploit/mcm_bridge.h` | no-reutilizable | dispositivo | ninguno | 31 | cabecera |
| `ThreeOneOSSix/exploit/mcm_bridge.m` | no-reutilizable | dispositivo | ninguno | 365 | puente MCM |
| `ThreeOneOSSix/exploit/wallpaper_zip.c` | referencia | no | ninguno | 150 | descompresor ZIP minimo |
| `ThreeOneOSSix/exploit/wallpaper_zip.h` | referencia | no | ninguno | 16 | cabecera |
| `ThreeOneOSSix/exploit/worse_query.h` | no-reutilizable | dispositivo | ninguno | 70 | cabecera documentada |
| `ThreeOneOSSix/exploit/worse_query.m` | no-reutilizable | dispositivo | ninguno | 1078 | escape 26.7+/27.x |

### gestalt (13)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/GestaltBaselineStore.swift` | directo | no | ninguno | 120 | baseline por clave |
| `ThreeOneOSSix/helpers/GestaltEditPolicy.swift` | directo | no | ninguno | 68 | merge y precedencia de ediciones |
| `ThreeOneOSSix/helpers/GestaltExplicitEdits.swift` | directo | no | ninguno | 55 | claves editadas explicitamente |
| `ThreeOneOSSix/helpers/GestaltKeys.swift` | referencia | no | ninguno | 164 | claves reales del sistema |
| `ThreeOneOSSix/helpers/GestaltPlistMerge.swift` | directo | no | ninguno | 64 | merge tipo patch |
| `ThreeOneOSSix/helpers/GestaltPresets.swift` | referencia | grant+systemgroup | ninguno | 658 | 31 presets y motor |
| `ThreeOneOSSix/helpers/GestaltRegionService.swift` | referencia | grant+systemgroup | ninguno | 391 | region y Siri AI |
| `ThreeOneOSSix/helpers/GestaltValueParser.swift` | directo | no | ninguno | 28 | parseo estricto fecha/data |
| `ThreeOneOSSix/helpers/IdentityComparator.swift` | directo | no | ninguno | 12 | comparacion case-insensitive |
| `ThreeOneOSSix/helpers/MGCacheLayout.swift` | referencia | grant+systemgroup | ninguno | 1103 | layout CacheData y slots |
| `ThreeOneOSSix/helpers/MobileGestaltService.swift` | referencia | grant+systemgroup | ninguno | 330 | cache MobileGestalt |
| `ThreeOneOSSix/helpers/RegionKeyPolicy.swift` | directo | no | ninguno | 76 | clave de region autoritativa |
| `ThreeOneOSSix/helpers/RegionTargets.swift` | directo | no | ninguno | 61 | 15 regiones objetivo |

### licencia (1)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/LicenseGate.swift` | no-reutilizable | red | medio | 164 | gate comercial hypersexresellers |

### limpiador (6)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/CleanerCatalog.swift` | directo | no | ninguno | 96 | orden y seleccion |
| `ThreeOneOSSix/helpers/CleanerHistory.swift` | directo | no | ninguno | 166 | historial y totales |
| `ThreeOneOSSix/helpers/CleanerMeasureCache.swift` | directo | no | ninguno | 153 | cache incremental por mtime |
| `ThreeOneOSSix/helpers/CleanerSafetyPolicy.swift` | directo | no | ninguno | 287 | blacklist, dev/ino, gate |
| `ThreeOneOSSix/helpers/CrashLogCleaner.swift` | directo | grant | ninguno | 106 | logs de crash |
| `ThreeOneOSSix/helpers/LimitedCleanerService.swift` | directo | grant | ninguno | 483 | scan/clean Library/Caches y tmp |

### migracion (10)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/MigrationAppResolver.swift` | adaptar | grant | bajo | 69 | resolver par origen/destino |
| `ThreeOneOSSix/helpers/MigrationCheckpointStore.swift` | directo | no | ninguno | 155 | receipts y journal |
| `ThreeOneOSSix/helpers/MigrationConfigBackupService.swift` | directo | grant | ninguno | 300 | paquetes .3106cfg |
| `ThreeOneOSSix/helpers/MigrationEngine.swift` | directo | grant | ninguno | 374 | actor de migracion |
| `ThreeOneOSSix/helpers/MigrationFileCopy.swift` | directo | grant | ninguno | 182 | copia por archivo + swap |
| `ThreeOneOSSix/helpers/MigrationModels.swift` | directo | no | ninguno | 208 | modelos y path math |
| `ThreeOneOSSix/helpers/MigrationRenameAuditor.swift` | directo | grant | ninguno | 134 | auditoria de plists |
| `ThreeOneOSSix/helpers/MigrationResumeService.swift` | directo | no | ninguno | 164 | deteccion y validacion de resume |
| `ThreeOneOSSix/helpers/MigrationTaskCenter.swift` | adaptar | no | medio | 161 | hub de tareas ObservableObject |
| `ThreeOneOSSix/helpers/MigrationTreeScanner.swift` | directo | grant | ninguno | 123 | snapshot de arbol |

### nucleo (16)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/AppTabNavigationState.swift` | referencia | no | medio | 260 | estado de pestanas y FeatureVisibility |
| `ThreeOneOSSix/helpers/DeviceCPU.swift` | directo | no | ninguno | 45 | familia de CPU (A10) |
| `ThreeOneOSSix/helpers/GrantRetry.swift` | directo | no | ninguno | 148 | reintento grant->body en EPERM |
| `ThreeOneOSSix/helpers/JailbreakDetector.swift` | directo | no | ninguno | 77 | deteccion de jailbreak por imagenes |
| `ThreeOneOSSix/helpers/KernelExploit.swift` | adaptar | exploit | ninguno | 192 | orquestador del acceso kernel |
| `ThreeOneOSSix/helpers/LanguageResolver.swift` | directo | no | ninguno | 56 | resolucion de idioma del sistema |
| `ThreeOneOSSix/helpers/Localization.swift` | directo | no | alto | 94 | AppLanguage y entorno SwiftUI |
| `ThreeOneOSSix/helpers/MG.swift` | directo | grant | ninguno | 13 | comprobacion O_RDWR |
| `ThreeOneOSSix/helpers/SBX.swift` | directo | dispositivo | ninguno | 22 | wrappers sandbox_extension_* |
| `ThreeOneOSSix/helpers/SandboxAccess.swift` | directo | grant | ninguno | 317 | fachada unica de grant por backend |
| `ThreeOneOSSix/helpers/SandboxDiagnostics.swift` | directo | no | ninguno | 118 | anillo de grants y export |
| `ThreeOneOSSix/helpers/SupportPolicy.swift` | directo | no | ninguno | 189 | matriz de soporte y motivos de rechazo |
| `ThreeOneOSSix/helpers/TaskCancellation.swift` | directo | no | ninguno | 67 | cancelacion cooperativa |
| `ThreeOneOSSix/helpers/TempSpaceRegistry.swift` | directo | no | ninguno | 144 | leases de tmp |
| `ThreeOneOSSix/helpers/TextPagination.swift` | directo | no | ninguno | 24 | paginacion de texto largo |
| `ThreeOneOSSix/helpers/Utils.swift` | adaptar | no | bajo | 175 | logger, AppInfo, ExploitStatus |

### parches (10)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/DevicePatchService.swift` | directo | grant | ninguno | 106 | fachada de dispositivo |
| `ThreeOneOSSix/helpers/PatchDraftCoordinator.swift` | adaptar | no | medio | 79 | import por URL/esquema |
| `ThreeOneOSSix/helpers/PatchDraftService.swift` | directo | no | ninguno | 272 | borradores desde archivos |
| `ThreeOneOSSix/helpers/PatchKeyStore.swift` | directo | no | ninguno | 72 | clave de contenido en Keychain |
| `ThreeOneOSSix/helpers/PatchPackageCodec.swift` | directo | no | ninguno | 499 | codec .3106 AES-GCM v1-v3 |
| `ThreeOneOSSix/helpers/PatchProjectLibrary.swift` | directo | no | ninguno | 411 | biblioteca en disco |
| `ThreeOneOSSix/helpers/PatchProjectModels.swift` | directo | no | ninguno | 345 | modelos, errores y validador de rutas |
| `ThreeOneOSSix/helpers/PatchProjectStore.swift` | adaptar | no | medio | 444 | store ObservableObject |
| `ThreeOneOSSix/helpers/PatchTransaction.swift` | directo | grant | ninguno | 1021 | journal, backup, restore |
| `ThreeOneOSSix/helpers/PatchWorkspaceService.swift` | directo | no | ninguno | 404 | workspace Documents/Patches |

### red (3)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/WiFiShareConnection.swift` | directo | red-local | ninguno | 512 | conexiones HTTP |
| `ThreeOneOSSix/helpers/WiFiSharePolicy.swift` | directo | no | ninguno | 191 | PIN, auth y contencion |
| `ThreeOneOSSix/helpers/WiFiShareServer.swift` | directo | red-local | bajo | 193 | servidor HTTP LAN |

### repo (7)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/AltStoreSourceAdapter.swift` | directo | red | ninguno | 138 | adaptador AltGallery |
| `ThreeOneOSSix/helpers/AppUpdateChecker.swift` | adaptar | red | ninguno | 202 | update via GitHub |
| `ThreeOneOSSix/helpers/AppVersionComparison.swift` | directo | no | ninguno | 36 | comparacion semantica |
| `ThreeOneOSSix/helpers/PackageRepositoryModels.swift` | directo | no | ninguno | 850 | modelos, validadores y limites |
| `ThreeOneOSSix/helpers/PackageRepositoryStore.swift` | adaptar | red | medio | 619 | store + cliente de red |
| `ThreeOneOSSix/helpers/RepositoryPresentationSupport.swift` | directo | red | bajo | 247 | formatters y pipeline de imagenes |
| `ThreeOneOSSix/helpers/StoreIconFallbackService.swift` | directo | red | ninguno | 115 | iconos via iTunes lookup |

### seguridad (4)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/AntiDetection.m` | no-reutilizable | no | ninguno | 20 | fork() sobrescrito |
| `ThreeOneOSSix/helpers/DisplayIdentity.h` | no-reutilizable | no | ninguno | 6 | cabecera de atestacion |
| `ThreeOneOSSix/helpers/DisplayIdentity.m` | no-reutilizable | no | ninguno | 47 | token y URL ofuscada |
| `ThreeOneOSSix/helpers/DisplayIdentityAttribution.swift` | no-reutilizable | no | alto | 169 | gesto oculto + hoja GPL |

### sistema (9)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/KeypadThemeService.swift` | referencia | grant | ninguno | 222 | PNG del teclado |
| `ThreeOneOSSix/helpers/LaunchArtworkRenderer.swift` | directo | no | ninguno | 109 | render aspect-fill PNG/KTX |
| `ThreeOneOSSix/helpers/LaunchArtworkService.swift` | referencia | grant | ninguno | 179 | snapshots SpringBoard |
| `ThreeOneOSSix/helpers/NotificationSoundPolicy.swift` | directo | no | ninguno | 52 | 5 formatos, 20 MB |
| `ThreeOneOSSix/helpers/NotificationSoundService.swift` | directo | grant | ninguno | 157 | sonidos por app |
| `ThreeOneOSSix/helpers/OnboardingStore.swift` | directo | no | ninguno | 63 | flag de onboarding |
| `ThreeOneOSSix/helpers/Respring.swift` | referencia | dispositivo | alto | 87 | respring via WebKit |
| `ThreeOneOSSix/helpers/SupervisedModeService.swift` | referencia | grant+systemgroup | ninguno | 159 | IsSupervised + auditoria |
| `ThreeOneOSSix/helpers/SystemSettingsService.swift` | referencia | grant+systemgroup | ninguno | 159 | footnote y asset tag |

### wallpaper (3)

| Archivo | Portabilidad | Requiere | Acoplamiento | LOC | Propósito |
|---|---|---|---|---:|---|
| `ThreeOneOSSix/helpers/WallpaperInstaller.swift` | referencia | grant | ninguno | 633 | instalacion transaccional |
| `ThreeOneOSSix/helpers/WallpaperLabModels.swift` | referencia | grant | ninguno | 903 | layout PosterBoard e inspector |
| `ThreeOneOSSix/helpers/WallpaperLabService.swift` | referencia | grant | ninguno | 479 | probe y store de paquetes |

## 3. Listas del análisis de reutilización

### No reutilizable
- `kexploit\*`
- `exploit\bad_query.*`
- `exploit\worse_query.*`
- `exploit\mcm_bridge.*`
- `helpers\DisplayIdentity.*`
- `helpers\DisplayIdentityAttribution.swift`
- `helpers\AntiDetection.m`
- `helpers\LicenseGate.swift`
- `helpers\MGImageReader.*`

### Solo referencia
- `helpers\ContainerStore.swift`
- `helpers\MGCacheLayout.swift`
- `helpers\GestaltPresets.swift`
- `helpers\MobileGestaltService.swift`
- `helpers\WallpaperInstaller.swift`
- `helpers\Respring.swift`
- `helpers\AppIconHelper.m`

### Adaptar
- `helpers\ScanCoordinator.swift`
- `helpers\PatchProjectStore.swift`
- `helpers\PackageRepositoryStore.swift`
- `helpers\MigrationTaskCenter.swift`
- `helpers\MigrationAppResolver.swift`
- `helpers\AppUpdateChecker.swift`
- `helpers\Utils.swift`

## 4. Formatos propios que la app debe seguir leyendo/escribiendo

| Extensión | Contenido | Escritor | Lector | Evidencia |
|---|---|---|---|---|
| `.3106` | Envelope plist binario (magic 3105PATCH) + payload AES-GCM con PatchProject y digests | PatchPackageCodec.encodeNew | PatchPackageCodec.inspect/decode | `ThreeOneOSSix\helpers\PatchPackageCodec.swift` |
| `.3105` | Identico a .3106 (compatibilidad heredada) | PatchPackageCodec | PatchPackageCodec | `ThreeOneOSSix\helpers\PatchDraftCoordinator.swift` |
| `.3106save` | ZIP Documents+Preferences+BackupManifest.plist con sidecar .manifest.plist | AppSaveBackupService.backup | AppSaveBackupService.restore | `ThreeOneOSSix\helpers\AppSaveBackupService.swift` |
| `.3106cfg` | ZIP Library/Preferences + manifest.json con hashes | MigrationConfigBackupService.exportPackage | MigrationConfigBackupService.importPackage | `ThreeOneOSSix\helpers\MigrationConfigBackupService.swift` |
| `.3106fullbackup` | ZIP con manifiesto y Gestalt+ConfigurationProfiles+Patches+BackupCenter | FullBackupService.createFullBackup | FullBackupService.restore | `ThreeOneOSSix\helpers\FullBackupService.swift` |
| `.tendies` | ZIP de descriptores de poster PosterBoard | WallpaperInstaller / WallpaperPackageStore | TendiesPackageInspector | `ThreeOneOSSix\helpers\WallpaperLabModels.swift` |
| `.3106-project.plist` | plist de workspace (schemaVersion, projectID, displayName) | PatchWorkspaceService | PatchWorkspaceService | `ThreeOneOSSix\helpers\PatchWorkspaceService.swift` |
| `journal.plist` | journal de transaccion de parche con estados | PatchTransaction | PatchTransaction.restore/inspectRestore | `ThreeOneOSSix\helpers\PatchTransaction.swift` |
| `receipt.json + journal.json` | recibos y journal de migracion | MigrationCheckpointStore | MigrationResumeService | `ThreeOneOSSix\helpers\MigrationCheckpointStore.swift` |
| `BackupManifest.plist (interno)` | manifiesto de snapshot/full backup | BackupCenter / FullBackupService | restore | `ThreeOneOSSix\helpers\BackupCenter.swift` |
| `manifest.json (BackupCenter)` | indice version 1 de records con sha256 | BackupCenter | BackupCenter | `ThreeOneOSSix\helpers\BackupCenter.swift` |
| `FileReplaceLog.plist` | registro persistente de reemplazos | FileReplaceService | FileReplaceService | `ThreeOneOSSix\helpers\FileReplaceService.swift` |
| `FileReplacePresets.plist` | presets app+ruta | FileReplaceService | FileReplaceService | `ThreeOneOSSix\helpers\FileReplaceService.swift` |
| `TempLeases.plist` | ledger de leases de tmp | TempSpaceRegistry | TempSpaceRegistry | `ThreeOneOSSix\helpers\TempSpaceRegistry.swift` |

## 5. Idiomas y claves

| Idioma | Claves | Bytes |
|---|---:|---:|
| English (`en`) | 1579 | 108355 |
| 简体中文 (`zh-Hans`) | 1579 | 105582 |
| Tiếng Việt (`vi`) | 1579 | 124441 |
| 한국어 (`ko`) | 1579 | 123450 |

