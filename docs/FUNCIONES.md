# Pestaña «Funciones» · herramientas reales sobre el motor

Build **0.2.0 (22)** · 2026-11-28 · Sustituye el placeholder de la antigua pestaña *Holo PJ*.

> Análisis de origen: `C:\Users\andres\Documents\deepseek-harness\default-workspace\afs-analisis\00-README.md`
> (la IPA del amigo es 3106 3.2.8 build 33, GPL-3.0, la misma del motor de JARVIS).

## 1 · Qué es

La pestaña central **Funciones** reúne las herramientas que la app de referencia
(3106 3.2.8) ofrece, implementadas sobre el motor real de JARVIS y con el diseño
de JARVIS. Tab bar: **Aim · Holo Arma · Funciones · Skins · Config**.

| Herramienta | Archivos | Qué hace de verdad |
|---|---|---|
| **Dispositivo** | `Features` → `Funciones/DispositivoView.swift` | Modelo/chip/iOS/build reales, matriz de compatibilidad por versión y build, estado del App Group, MobileGestalt de solo lectura (región, modelo, clase, build), licencia/UDID enmascarados. Copia de informe. |
| **Archivos** | `Funciones/ArchivosView.swift`, `Funciones/InspectorArchivoView.swift` | Catálogo real de contenedores (mapa de worse_query → MCM → metadata), navegación de carpetas con tamaños/fechas/permisos, medición con presupuesto, inspector texto/hex/plist/imagen, exportar, renombrar, chmod, crear carpeta y borrar con confirmación. |
| **Copias** | `Funciones/BackupCenterView.swift` | Snapshots reales de `Documents`, `Library/Preferences` y `Library/Application Support` de las apps elegidas, con manifiesto y restauración (copia automática previa). Límite 350 MB, omite archivos > 100 MB. |
| **Paquetes .3106** | `Funciones/PaquetesView.swift` | Importación de `.3106`/`.3105`, inspección por el códec del motor, aplicación con backup+journal+SHA-256 y restauración de originales. |
| **Limpiador** | `Funciones/LimpiadorView.swift` | Escaneo real de `Library/Caches` y `tmp` de los contenedores con presupuesto, y liberación solo de caché/temporales (nunca datos de usuario). |
| **Wi-Fi** | `Funciones/WiFiView.swift`, `Funciones/ShareServer.swift` | Servidor HTTP local con PIN (puertos 8080–8099): lista y descarga desde el navegador del ordenador, y subida con `curl -T`. |
| **Diagnóstico** | `Funciones/DiagnosticoView.swift` | Sonda de acceso real, mapa de contenedores, estado del journal y del blindaje, notas de reparación, «Reiniciar caché de acceso» (swap de worse_query), copia del informe. |
| **Registro** | `Funciones/RegistroView.swift` | Log real de la app (`state.logs`) con copiar/borrar. |
| **Créditos** | `Funciones/CreditosView.swift` | Atribuciones GPL del motor y aviso de licencia (cumplimiento GPLv3). |

## 2 · Motor: delta 3.2.8

`Sources/Engine/` se ha completado con lo que faltaba de la capa Swift de 3106 3.2.8
(el C/ObjC ya era byte-idéntico):

- **`SupportPolicy.swift` (nuevo)**: rangos verificados (26.0–26.6.1 bad_query ·
  26.7–26.7.2 y 27.0–27.2 worse_query+App Group · 27.3 beta 1 build `24C5037i`),
  motivo de rechazo, sonda con caché de 30 s, reparación del swap de
  `Library/Caches` (error `-5`) con throttle de 60 s y «Reiniciar caché».
- **`ExploitSupport.backend`** ahora consulta `SupportPolicy` (antes aceptaba
  cualquier iOS 27.x, incluidos 27.3 beta 2+/27.4+ donde Apple cerró worse_query).
- **`ContainerResolver.invalidate`** se llama al reparar, para no servir rutas
  obsoletas de containermanagerd.

Pendiente para la siguiente build (por riesgo de regresión sobre un flujo que ya
funciona en clientes): retry de escritura `EPERM/EACCES` con re-grant, grant por
directorio destino y escritura in-place verificada en `PatchEngine`.

## 3 · Límites y decisiones

- **No se porta** la escritura de MobileGestalt/región/Siri AI, el modo
  supervisado, el teclado, el launch artwork ni la migración entre apps: exigen
  reinicio, pueden provocar bootloop/DFU y no aportan al público de Free Fire.
  La pestaña muestra esos datos en **solo lectura** y lo explica.
- El catálogo de contenedores muestra el nombre aproximado a partir del bundle ID
  (sin LaunchServices), por eso los apps conocidas tienen nombre amigable y el
  resto el identificador.
- Depende de la firma con **App Group** en iOS 26.7+/27.x, igual que el motor.

## 4 · Verificación

- Validación estática: balance de delimitadores, imports, duplicados de tipos y
  referencias entre archivos (`tools/validar-funciones.py`).
- Compilación real: Codemagic (`codemagic.yaml`, workflow `ios-unsigned`).
- Comportamiento en dispositivo: solo verificable instalando la IPA firmada con
  ESign/GBox y un certificado con App Groups (iOS 26.7+/27.x).
