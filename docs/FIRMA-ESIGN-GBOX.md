# Firmar la IPA con ESign o GBox

**Requisito:** una `.ipa` **SIN FIRMAR** (la genera el workflow de GitHub Actions: `OyeSiri-<versión>-<build>-unsigned.ipa`).
**App:** OYE SIRI · bundle `com.oyesiri.app` · iOS 17+ · P0 con datos mock.

---

## ESign

1. Pasa el `.ipa` al iPhone (AirDrop, Archivos, Telegram…).
2. Abre **ESign** → pestaña **Firmar** (o *App*).
3. **Importar** la `.ipa`.
4. Elige el **certificado (.p12)** y su contraseña, y el **perfil (.mobileprovision)**.
   - Si el perfil no incluye `com.oyesiri.app`, activa la opción de **cambiar Bundle ID** (ESign lo reescribe al del perfil). En P0 no rompe nada.
   - Asegura que el **UDID** del iPhone está en el perfil (Ad Hoc/desarrollo).
5. Pulsa **Firmar** y luego **Instalar**.
6. Confía en el perfil: Ajustes → General → VPN y gestión de dispositivos → Confiar.

## GBox

1. Abre **GBox** → **Sign** / **Firma**.
2. Importa la `.ipa` desde Archivos.
3. Selecciona **certificado** y **perfil** (o usa la firma automática con tu cuenta de desarrollador si GBox la tiene configurada).
4. Si el perfil no coincide con el bundle, deja que GBox lo reasigne o elige un perfil con App ID `com.oyesiri.app`.
5. Pulsa **Sign** y **Install**.

---

## Notas importantes

| Tema | Detalle |
|---|---|
| **App Groups (solo P1+)** | Para el motor de contenedores (`worse_query`) en iOS 26.7+/27 el perfil **debe** llevar App Groups. En P0 (mock) **no hace falta**. |
| **Caducidad** | Un perfil Apple ID gratuito caduca en 7 días; uno de proveedor, según su fecha (el visto en tus bases caduca el 2027-08-06). |
| **Re-firmar** | Cualquier cambio de código obliga a bajar la nueva IPA del CI y volver a firmar. |
| **Bundle ID** | `com.oyesiri.app`. Cambiarlo al firmar no afecta a P0. En P1 debe coincidir con el App ID del perfil. |
| **No App Store** | Esta app no va a App Store/TestFlight; solo sideloading. |
| **Si no instala** | Revisa: UDID en el perfil, certificado vigente, que la IPA sea *unsigned*, tamaño < límite del firmador, y que el perfil no esté revocado. |

---

## Verificar la IPA antes de firmar (opcional, en PC)

```powershell
# Tamaño y SHA-256 (compáralo con IPA-SHA256.txt del workflow)
Get-FileHash .\OyeSiri-0.1.0-1-unsigned.ipa -Algorithm SHA256

# Contenido (debe tener Payload/OyeSiri.app/OyeSiri y NO _CodeSignature)
python -c "import zipfile;z=zipfile.ZipFile('OyeSiri-0.1.0-1-unsigned.ipa');print(len(z.namelist()),'entradas');print([n for n in z.namelist() if n.endswith('mobileprovision') or 'CodeResources' in n] or 'sin firma: OK')"
```
