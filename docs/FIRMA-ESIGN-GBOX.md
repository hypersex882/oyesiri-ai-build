# Firmar la IPA de JARVIS con ESign o GBox

**Versión vigente:** 0.3.12 (build 37) · archivo `Jarvis-0.3.12-37-unsigned.ipa`

## Importante: re-firmar ya no bloquea

La app se distribuye **sin firmar**. Puedes firmarla con tu certificado/perfil con normalidad:

- Si ESign/GBox reescribe el **Bundle ID** porque tu perfil no es wildcard, **no pasa nada**: la app ya no se bloquea por eso.
- Lo que **NO** debes hacer es modificar el **interior** de la app:
  - No editar el binario `OyeSiri` ni parchearlo.
  - No reemplazar `Assets.car`, iconos ni recursos.
  - No inyectar dylibs/tweaks.
- Si haces cualquiera de esas modificaciones, la app se bloquea con **SEC-1** y el Estudio recibe la alerta del ataque.

## Antes de firmar

1. Usa la IPA oficial **0.3.12 (37)**.
2. Necesitas un certificado (`.p12`) vigente y un perfil (`.mobileprovision`) con el **UDID del iPhone** incluido.
3. El perfil puede ser wildcard o con App ID explícito; si ESign/GBox reescribe el Bundle ID, es válido.
4. Para iOS 26.7+/27 el perfil debe incluir **App Groups** para que funcione el motor de contenedores (no afecta a la firma ni al login).
5. No instales IPAs de otras apps (3106, HyperSex, etc.) como si fueran JARVIS.

## ESign

1. Pasa la `.ipa` al iPhone (Archivos, Telegram, AirDrop…).
2. ESign → pestaña **Firmar** → **Importar** la IPA.
3. Selecciona el **certificado (.p12)** con su contraseña y el **perfil (.mobileprovision)**.
4. **No** actives “inject dylib”, tweaks ni parches.
   - El Bundle ID y el nombre puedes dejarlos como vienen o como los ponga el perfil; la app lo acepta.
5. Pulsa **Firmar** y luego **Instalar**.
6. Confía el perfil: Ajustes → General → VPN y gestión de dispositivos → Confiar.
7. Abre JARVIS e introduce la licencia/UDID que correspondan.

## GBox

1. GBox → **Sign / Firmar** → importa la `.ipa`.
2. Selecciona certificado y perfil (o la firma automática de tu cuenta).
3. **No** actives inyección de dylibs/tweaks ni modifiques el interior de la app.
4. Firma, instala y confía el perfil igual que en ESign.

## Errores frecuentes y qué significan

| Mensaje / síntoma | Causa | Solución |
|---|---|---|
| **SEC-1** “JARVIS se ha bloqueado en este dispositivo por seguridad” | Se modificó el contenido de la app (binario, `Assets.car`, recursos o la política de red) | Borrar la app e instalar la IPA oficial **sin modificar el interior** |
| **SEC-2** | Entorno no confiable: jailbreak, Frida, depurador o inyección | Usar un iPhone limpio y firmar sin inyectar dylibs |
| **SEC-9** | Bloqueo remoto temporal del servidor (kill-switch) | Esperar unos minutos; si persiste, contactar con soporte |
| “Actualización requerida” | Build antigua (< 37) | Instalar la **0.3.12 (37)** |
| “Clave incorrecta” / “No se pudo validar la clave” | Licencia o UDID, no es la firma | Revisar la clave y el UDID con soporte |
| La app se cierra sola al abrir en iOS 26.5 | Build 0.3.10 antigua (crash corregido en 0.3.11) | Instalar la **0.3.12 (37)** |

## Si la app queda bloqueada

1. **No pulses “Volver a comprobar” varias veces**: cada intento suma violaciones y puede cerrar la app o banear temporalmente la conexión.
2. Borra la app.
3. Vuelve a instalar la IPA oficial sin modificar su interior (sin inyectar dylibs ni reemplazar archivos).
4. Si sigue apareciendo SEC-1, envía a soporte:
   - Captura de ESign/GBox con el Bundle ID y la versión.
   - Modelo de iPhone y versión de iOS.
   - Si la app se cierra sola: archivo `.ips` de Ajustes → Privacidad y seguridad → Análisis y mejoras → Datos de análisis.

## Nunca

- No edites el binario, `Assets.car`, iconos ni recursos de la app.
- No inyectes dylibs/tweaks.
- No instales IPAs de otras apps ni IPAs firmadas por terceros.
- No pulses repetidamente “Volver a comprobar” con la pantalla de bloqueo.
