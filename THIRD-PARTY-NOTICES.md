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

El conjunto se distribuye bajo **GNU GPL v3.0** (ver `LICENSE-GPLv3.txt`).
El código fuente completo de esta app se entrega junto con cada IPA en el
asset `app-ios.zip` del release.

### Sin garantía

ESTE SOFTWARE SE PROPORCIONA «TAL CUAL», SIN GARANTÍA DE NINGÚN TIPO. El uso
para modificar aplicaciones de terceros puede violar sus términos de servicio
y provocar bloqueos de cuenta. El usuario asume ese riesgo.
