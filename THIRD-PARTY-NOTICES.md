# Avisos de terceros

## OYE SIRI

Copyright (C) 2026 hypersex882. Todos los derechos reservados salvo las
partes indicadas abajo.

## Motor de acceso al sandbox e inyección (GPLv3)

Este proyecto incluye código derivado de:

- **3106** — gestor de contenedores iOS sin jailbreak, por QuinnTang74 y
  colaboradores. Licencia **GNU GPL v3.0**. https://github.com/QuinnTang74/3106
- **worse_query** — escape de sandbox de Taj C (forcequitOS), GPL-3.0-or-later.
  https://github.com/forcequitOS/worse_query
- **WQ Files** — ideas de seguridad de producto de Christoph Kolbicz,
  GPL-3.0-or-later. https://github.com/kolbicz/WQFiles
- **bad_query** — backend de acceso para iOS 26.0–26.6.1 incluido en 3106.

Los archivos derivados son:

- `Sources/Engine/Exploit/bad_query.c/.h`
- `Sources/Engine/Exploit/worse_query.m/.h`
- `Sources/Engine/Exploit/mcm_bridge.m/.h`
- `Sources/Engine/Patch/PatchProjectModels.swift`
- `Sources/Engine/Patch/PatchPackageCodec.swift`
- `Sources/Engine/ExploitSupport.swift`
- `Sources/Engine/ContainerResolver.swift`
- `Sources/Engine/PatchEngine.swift`
- `Sources/Engine/SafeFileWriter.swift` (escritor in-place verificado, derivado de `VerifiedFileWriter`/`writeDataInPlace`)
- `Sources/Engine/EngineTargetValidator.swift` (validación de symlinks e intermedios, derivada de `validateFileTarget`/`validateDirectoryTarget`)
- `Sources/Engine/SupportPolicy.swift` (rangos y gate de compatibilidad, sonda y reparación de la caché de acceso)
- `Sources/Engine/GrantRetry.swift` (reintentos de grant y `withGrant`, derivados de `SandboxAccess`/`GrantRetry`)
- `Sources/Engine/FileReplace/FileReplaceService.swift` (reemplazo manual con backup, log y presets, derivado de `FileReplaceService`)
- `Sources/Features/Files/FileReplaceView.swift` (interfaz del reemplazo manual, reimplementada sobre SwiftUI)
- `Sources/Funciones/` (hub de herramientas: reimplementación propia de la superficie funcional de 3106 — archivos, limpiador, copias, paquetes, diagnóstico y transferencia Wi-Fi)

### Cadena kernel iOS 17 / 18 (GPL-3.0)

Los archivos `Sources/Engine/Kernel/` son un port de la cadena kernel de la app
de referencia 3106 3.2.8 (GPL-3.0) y de sus proyectos de origen:

- **Dopamine** — opa334 y colaboradores: base de la explotación del kernel en
  iOS 17/18 (GPL-3.0). https://github.com/opa334/Dopamine
- **darksword-kexploit-fun** — `kexploit_opa334.m`/`offsets.m`/`krw.m`/`kutils.m`
  derivados de esa base (GPL-3.0).
- **FilzaSlop** — 0xjohnnydev / CrazyMind90: escape de sandbox por parcheo de
  `ucred`/`sandbox ext_set` (`sandbox_escape.m`).

Los árboles de offsets cubren iOS 17.0–17.7.x y 18.0–18.7.1; Apple parcheó las
CVE-2025-43510 / CVE-2025-43520 en iOS 18.7.2, por lo que 18.7.2+ queda fuera
por diseño. A10 + iOS 17 se rechaza (la cadena cuelga el dispositivo).

### Atribuciones adicionales del proyecto 3106

El hub «Funciones» y la política de compatibilidad se apoyan en los mismos
proyectos que acredita 3106 en su `NOTICE.md`:

- **wqmanager** — política de seguridad y medición presupuestada del limpiador (GPL-3.0-or-later).
- **gestaltx** — referencia de claves MobileGestalt y modelo de dispositivo (GPL-3.0-or-later).
- **yumedit** — referencia de mapeos de Siri AI y guardas de cambio de región (GPL-3.0-or-later).
- **erosion** — temas de teclado, MobileGestalt y resping (GPL-3.0-or-later).
- **AltStore / AltGallery** — formato de manifiesto de fuentes (MIT).

El conjunto se distribuye bajo **GNU GPL v3.0** (ver `LICENSE-GPLv3.txt`).
El código fuente completo de esta app se entrega junto con cada IPA en el
asset `app-ios.zip` del release.

### Sin garantía

ESTE SOFTWARE SE PROPORCIONA «TAL CUAL», SIN GARANTÍA DE NINGÚN TIPO. El uso
para modificar aplicaciones de terceros puede violar sus términos de servicio
y provocar bloqueos de cuenta. El usuario asume ese riesgo.
