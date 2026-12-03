# Licencias JARVIS (`Jrv-`) — 0.10.5

A partir de la 0.10.5, JARVIS usa una **familia propia de licencias** con el
prefijo `Jrv-`, separada de las claves `Hyp-` de la app de referencia.

## 1. Formato

```
Jrv-748963EA10439026
Jrv- + 16 caracteres hexadecimales (mayúsculas o minúsculas)
```

- La app acepta `Jrv-...` (nuevas) y `Hyp-...` (antiguas, compatibilidad).
- Es indiferente escribir el prefijo en mayúsculas o minúsculas.

## 2. Cómo se crean (panel)

1. Entra en **hypersexresellers.com** → **Licencias** → **Crear**.
2. En el selector **APP** elige **JARVIS**.
3. Elige plan y cantidad y genera: las claves saldrán `Jrv-...`.
4. Se gestionan (pausar/banear/borrar/renovar) igual que el resto de claves;
   el listado muestra la app como **JARVIS**.

## 3. Cómo funciona (técnico)

| Capa | Cambio |
|---|---|
| App JARVIS | `RemoteConfig.licensePrefix = "jrv-"` y regex `^(Jrv|Hyp)-[A-Za-z0-9]{8,32}$` (case-insensitive). `AuthService` envía la clave en mayúsculas. |
| Estudio (`server.py`) | `validate_remote_license()` detecta `JRV-` y llama a `validate_jarvis_license()`, que consulta el endpoint nuevo del worker. Las `HYP-` siguen por `validate_panel_license()`. |
| Worker de licencias (`rx7licen`) | Nueva app **"6"** (JARVIS) en D1 `keys`: generación `Jrv-...` desde `/__keys` y validación en `POST /jarvis/validate`. El endpoint `/validate` de la app de referencia no busca estas claves (separación). |
| Panel (`hyperlic`) | La app "6" se sembró en `hl_apps` (nombre **JARVIS**); el listado de apps y la creación la muestran. |

### Respuesta del endpoint JARVIS

```json
POST https://rx7licen.hypersexapp.workers.dev/jarvis/validate
{"key":"Jrv-748963EA10439026"}

{"ok":1,"success":true,"state":"active","app":"6","plan":"mes",
 "note":"Licencia JARVIS · mes","expires_at":1798860516,"activated_at":1796268516}
```

Estados posibles: `expired`, `paused`, `banned`, `not_active` (se mapean a
«licencia vencida/no válida» en el Estudio), `rate_limited`.

## 4. Verificación realizada

- Clave de pruebas temporal (plan mes, 30 días, nota `demo-dsh`; no se publica):
  - worker JARVIS → `success:true`, `app:"6"`;
  - app antigua `/validate` → **404 not_found** (separación correcta);
  - Estudio `/api/license/check` → `valid:true`, `plan:"mes"`,
    nota «Licencia JARVIS · mes».
- Las claves `Hyp-` siguen su camino anterior (sin cambios).

## 5. Despliegue (ya realizado) y rollback

- Worker `rx7licen`: desplegado el 2026-12-03 03:26 UTC (versión
  `70f0c476-a494-4090-8150-205ab1aa86c5`). **Se desplegó sin el binding R2**
  (`hyperlic-signed`) porque R2 no está habilitado ahora mismo en la cuenta; las
  licencias y el panel funcionan, pero la firma web/copias firmadas que usan R2
  quedan sin servicio hasta habilitar R2 y volver a desplegar con
  `[[r2_buckets]]` (la config original `wrangler.toml` se conserva intacta).
- Servidor Estudio: reiniciado con el código nuevo `server.py`.
- Backups previos en `skins-build/licencias-backup-20261202-231258/`
  (worker, configs, panel, `server.py` y `RemoteConfig.swift`).
- Rollback worker: desplegar el backup
  `licencias-backup-.../rx7licen-worker.js` (con R2 habilitado) o
  `wrangler rollback`; rollback Estudio: restaurar `estudio-server.py` y
  reiniciar.
