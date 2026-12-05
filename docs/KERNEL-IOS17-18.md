# Kernel iOS 17 / 18 · compatibilidad ampliada (build 0.3.0)

**Fecha:** 2026-11-28 · **Referencia:** la foto de `Desktop\afs` muestra la matriz
de 3106: iOS 17.0–17.7.x · iOS 18.0–18.7.1 (kernel), 26.0–26.6.1 (bad_query),
26.7–26.7.2 y 27.0–27.2 (worse_query), 27.3 beta 1 (24C5037i).

> **Actualización 0.10.25:** la build única ya incluye la cadena kernel
> (`project.yml` compila `Engine/Kernel/**` con `KERNEL_BUILD=1`). La misma
> IPA cubre iOS 17/18 con kernel y iOS 26/27 con los motores A/B; ya no hace
> falta una build kernel separada (`project-kernel.yml` queda como variante
> histórica).

## 1 · Qué se ha hecho

JARVIS incorpora ahora la **cadena kernel** de la app de referencia para
soportar iOS 17.0–17.7.x y 18.0–18.7.1, que hasta la 0.2.2 se quedaban fuera
(la app mostraba «no soportado» en esos iOS).

| Pieza | Archivo | Qué hace |
|---|---|---|
| Kernel R/W + offsets | `Sources/Engine/Kernel/kexploit_opa334.m`, `offsets.m`, `krw.m`, `kutils.m` | Explota el kernel del iPhone (iOS 17/18) y deja primitivas de lectura/escritura. |
| Escape de sandbox | `Sources/Engine/Kernel/sandbox_escape.m` | Parchea `ucred`/`sandbox ext_set` para que el proceso salga del sandbox con acceso de lectura/escritura. |
| Orquestador Swift | `Sources/Engine/KernelSupport.swift` | Guards (versión, A10+iOS17, jailbreak), ejecución en segundo plano y sonda real (`sandbox_access_is_active`). |
| Backend | `Sources/Engine/ExploitSupport.swift` | Nuevo backend `.kernel`; `grant()` devuelve el handle 0 (no hay token que pedir) y `probe()` comprueba el acceso real. |
| Gate | `Sources/Engine/SupportPolicy.swift` | Matriz actualizada: kernel 17.0–17.7.x y 18.0–18.7.1; 18.7.2+ explicado por CVE; A10+iOS17 vetado. |
| UI | `Sources/Features/Aim/ActivationBar.swift`, `AppState.swift` | Fila **KERNEL BLOQUEADO / DESBLOQUEAR** (una vez por lanzamiento). Sin desbloquear no se puede preparar Aim/Holo. |
| Hub | `Sources/Funciones/FuncionesHubView.swift` | Fila KERNEL con el estado del desbloqueo. |

## 2 · Reglas de seguridad

- La cadena **nunca se ejecuta sola**: el usuario pulsa **DESBLOQUEAR** (10–30 s,
  el iPhone puede congelarse un momento).
- El acceso **dura lo que dura el proceso**: al cerrar la app hay que volver a
  desbloquear.
- **A10 + iOS 17 se rechaza** (la cadena cuelga y reinicia el dispositivo); el
  gate está tanto en Swift como en el C (`offsets_init`).
- **iOS 18.7.2+ se rechaza** con explicación (Apple parcheó CVE-2025-43510 y
  CVE-2025-43520).
- **Jailbreak detectado**: se rechaza la cadena (el resultado no sería fiable y
  puede chocar con tweaks cargados).
- Tras el escape, las escrituras de AIM/Holo siguen usando el mismo motor con
  backup + journal + verificación SHA-256: la cadena **solo aporta acceso**.

## 3 · Cómo probarlo

1. Instala la build `0.3.0 (25)` en un iPhone iOS 17.0–17.7.x o 18.0–18.7.1
   (no A10 + iOS 17, no 18.7.2+). **Usa un dispositivo de pruebas.**
2. Entra con licencia/UDID.
3. En **Aim** verás la fila **KERNEL BLOQUEADO** → pulsa **DESBLOQUEAR**.
4. Espera 10–30 s. Debe pasar a **KERNEL ACTIVO** y entonces elegir Aim/Holo
   funciona igual que en 26/27 (PREPARADO → ACTIVAR en el 40%).
5. Si falla, la app lo dice con el código de error y **no escribe nada** en el
   juego.

## 4 · Riesgos reales (leer)

- Una cadena kernel mal portada o con offsets que no cuadren **puede provocar un
  kernel panic y reiniciar el iPhone** (recuperable, no es un brick). Por eso
  esta build es **experimental** y no se ha publicado en el servidor.
- No se ha podido probar en hardware desde este entorno (Windows, sin iPhone):
  la verificación es de compilación y revisión de código. La prueba en
  dispositivo corre por tu cuenta.
- Es código GPL-3.0 (Dopamine/darksword/FilzaSlop): se mantienen los avisos en
  `THIRD-PARTY-NOTICES.md`.
- No se debe publicar como actualización obligatoria hasta validarla.

## 5 · Qué NO cambia

- iOS 26.0–26.6.1 sigue con `bad_query`; 26.7+/27.0–27.2 con `worse_query`.
- Aim/Holo/Skins/Config y el flujo PREPARADO → ACTIVAR (40%) no cambian.
- El servidor de actualizaciones no se toca.
