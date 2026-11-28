# Pestaña «Funciones» · herramientas reales sobre el motor

Build **0.2.2 (24)** · 2026-11-28 · Sustituye el placeholder de la antigua pestaña *Holo PJ*.

> Análisis de origen: `C:\Users\andres\Documents\deepseek-harness\default-workspace\afs-analisis\00-README.md`
> (la IPA del amigo es 3106 3.2.8 build 33, GPL-3.0, la misma del motor de JARVIS).

## 1 · Qué es

La pestaña central **Funciones** reúne las herramientas del motor de JARVIS con
el diseño de JARVIS. Tab bar: **Aim · Holo Arma · Funciones · Skins · Config**.

En la **0.2.2** se retiraron de la pestaña **Archivos, Copias, Wi-Fi, Registro y
Créditos**: la pestaña queda solo con lo que se usa de verdad y sin pantallas de
soporte que añadían ruido. Las atribuciones GPL del motor siguen en
`THIRD-PARTY-NOTICES.md` (repo) y en la documentación del proyecto.

| Herramienta | Archivos | Qué hace de verdad |
|---|---|---|
| **Dispositivo** | `Funciones/DispositivoView.swift` | Modelo/chip/iOS/build reales, matriz de compatibilidad por versión y build, estado del App Group, MobileGestalt de solo lectura (región, modelo, clase, build), licencia/UDID enmascarados. Copia de informe. |
| **Diagnóstico** | `Funciones/DiagnosticoView.swift` | Sonda de acceso real, mapa de contenedores, estado del journal y del blindaje, notas de reparación, «Reiniciar caché de acceso» (swap de worse_query), copia del informe. |
| **Limpiador** | `Funciones/LimpiadorView.swift` | Escaneo real de `Library/Caches` y `tmp` de los contenedores con presupuesto; selección por grupo (Todos/Ninguno) y liberación solo de lo marcado (nunca datos de usuario ni el juego). |
| **Paquetes .3106** | `Funciones/PaquetesView.swift` | Importación de `.3106`/`.3105`, inspección por el códec del motor, aplicación con backup+journal+SHA-256 y restauración de originales. |

El hub muestra el estado del motor (compatibilidad, backend, App Group, sesión de
parches, contenedores y paquetes importados) y avisa de que **nada se escribe en
el juego desde esta pestaña**: la escritura solo ocurre al pulsar ACTIVAR en
Aim/Holo, con preparación previa y copia de originales.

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
