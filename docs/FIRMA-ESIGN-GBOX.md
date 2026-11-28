# Firmar la IPA de JARVIS con ESign o GBox

**Versión vigente:** 0.3.11 (build 36) · archivo `Jarvis-0.3.11-36-unsigned.ipa`
**Identidad que NO se puede modificar al firmar:**

- Bundle ID: `com.apple.mobile.MobileHouseArrest`
- Nombre visible: `JARVIS`
- Ejecutable: `OyeSiri`
- Icono: el original (no personalizarlo)

La app se distribuye **sin firmar**. Cualquier cambio de identidad, nombre o icono hace que el anti-tamper la bloquee con **SEC-1**. Es la causa más común de “JARVIS se ha bloqueado en este dispositivo por seguridad”.

## Antes de firmar

1. Confirma que la IPA es la oficial 0.3.11 (36) y que **no** está firmada (no debe llevar `_CodeSignature` ni `embedded.mobileprovision`).
2. Usa un certificado (`.p12`) vigente y su perfil (`.mobileprovision`) con el **UDID del iPhone** del cliente incluido.
3. El perfil debe permitir conservar el Bundle ID:
   - **Recomendado:** perfil con **App ID wildcard** (`*`).
   - Un perfil con **App ID explícito distinto** obliga a ESign/GBox a reescribir el Bundle ID; si lo reescribe, la app se bloqueará con SEC-1.
4. Si el iPhone tiene **iOS 26.7 o superior**, el perfil debe incluir **App Groups** para que funcione el motor de contenedores (no afecta a la firma ni al login).
5. No instales IPAs de otras apps (3106, HyperSex, etc.) como si fueran JARVIS.

## ESign

1. Pasa la `.ipa` al iPhone (Archivos, Telegram, AirDrop…).
2. ESign → pestaña **Firmar** → **Importar** la IPA.
3. Selecciona el **certificado (.p12)** con su contraseña y el **perfil (.mobileprovision)**.
4. En los campos de firma:
   - **Bundle ID:** déjalo como `com.apple.mobile.MobileHouseArrest` (no lo edites).
   - **App Name / nombre:** déjalo como `JARVIS` (no lo edites).
   - **Icono:** no lo cambies.
   - **No** actives “inject dylib”, tweaks ni parches.
   - Si ESign avisa de que el perfil no coincide y ofrece **cambiar el Bundle ID**, **cancela**: ese perfil no sirve. Usa uno wildcard o uno dado de alta para ese App ID.
5. Pulsa **Firmar** y luego **Instalar**.
6. Confía el perfil: Ajustes → General → VPN y gestión de dispositivos → Confiar.
7. Abre JARVIS e introduce la licencia y el UDID que correspondan.

## GBox

1. GBox → **Sign / Firmar** → importa la `.ipa`.
2. Selecciona certificado y perfil (o la firma automática de tu cuenta si la tienes configurada).
3. **No modifiques** Bundle ID, nombre ni icono. **No** actives inyección de dylibs/tweaks.
4. Firma, instala y confía el perfil igual que en ESign.

## Errores frecuentes y qué significan

| Mensaje / síntoma | Causa | Solución |
|---|---|---|
| **SEC-1** “JARVIS se ha bloqueado en este dispositivo por seguridad” | Se cambió el Bundle ID, el nombre, el ejecutable o el icono al firmar (o se modificaron los assets) | Borrar la app y volver a firmar **sin cambiar nada** de la identidad |
| **SEC-2** | Entorno no confiable: jailbreak, Frida, depurador o inyección | Usar un iPhone limpio y firmar sin inyectar dylibs |
| **SEC-9** | Bloqueo remoto temporal del servidor (kill-switch) | Esperar unos minutos; si persiste, contactar con soporte |
| “Actualización requerida” | Build antigua (< 36) | Instalar la **0.3.11 (36)** |
| “Clave incorrecta” / “No se pudo validar la clave” | Licencia o UDID, no es la firma | Revisar la clave y el UDID con soporte |
| La app se cierra sola al abrir en iOS 26.5 | Build 0.3.10 antigua (crash corregido en 0.3.11) | Instalar la **0.3.11 (36)** |

## Si la app queda bloqueada

1. **No pulses “Volver a comprobar” varias veces**: cada intento suma violaciones y puede cerrar la app o banear temporalmente la conexión.
2. Borra la app.
3. Revisa en ESign/GBox el **Bundle ID** que está firmando (debe ser exactamente `com.apple.mobile.MobileHouseArrest`).
4. Vuelve a firmar con un perfil compatible (wildcard) y sin tocar nombre/icono.
5. Instala de nuevo.

Si sigue apareciendo SEC-1, envía a soporte:

- Captura de la pantalla de ESign/GBox donde se vea el Bundle ID y la versión.
- Modelo de iPhone y versión de iOS.
- Si la app se cierra sola: archivo `.ips` de Ajustes → Privacidad y seguridad → Análisis y mejoras → Datos de análisis.

## Nunca

- No cambies el Bundle ID, nombre visible, ejecutable ni icono.
- No actives “inject dylib” ni tweaks.
- No instales IPAs de otras apps ni IPAs firmadas por terceros.
- No pulses repetidamente “Volver a comprobar” con la pantalla de bloqueo.
