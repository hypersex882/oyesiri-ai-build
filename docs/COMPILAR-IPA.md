# Cómo obtener la .ipa (sin firmar) para ESign / GBox

> **Windows no puede compilar iOS.** No hay SDK de iOS ni Xcode para Windows.
> La IPA se genera en macOS: en este proyecto, con **GitHub Actions** (gratis en repo público). El resultado es un **`.ipa` SIN FIRMAR**, que es justo lo que ESign/GBox necesitan.

---

## Opción A · GitHub Actions desde la web (recomendada, 5 minutos)

1. Entra en <https://github.com/new> y crea un repositorio:
   - Nombre: `oyesiri-app` (o el que quieras).
   - **Privado** (recomendado) o público.
   - No marques README ni .gitignore.
2. En el repo vacío, pulsa **uploading an existing file**.
3. Arrastra **el contenido de `app-ios.zip`** (no el ZIP: su contenido).
   - Debe quedar `project.yml` en la raíz del repo y la carpeta `.github/workflows/` dentro.
   - Si el navegador no sube la carpeta oculta `.github`, créala con *Add file → Create new file* ruta `.github/workflows/build-unsigned-ipa.yml` y pega el contenido del archivo del proyecto.
4. Commit.
5. Ve a **Actions → Build unsigned IPA → Run workflow** (rama `main`).
6. Espera ~5–10 min. Descarga el artefacto **`oyesiri-unsigned-ipa`**.
   - El artefacto de GitHub es un `.zip`; dentro está `OyeSiri-0.1.0-1-unsigned.ipa` y su SHA-256.
   - En iPhone: Archivos → descomprime el zip y guarda la `.ipa`.
7. **Firma con ESign o GBox** (ver `FIRMA-ESIGN-GBOX.md`).

> Si el build falla: abre el paso en rojo, copia el error y pásamelo; lo corrijo.

### Opción A+ · Directo como Release

Si creas un tag `v0.1.0` (o haces `git tag v0.1.0 && git push --tags`), el workflow publica además un **Release** con la `.ipa` como descarga directa (sin ZIP intermedio). Útil para pasársela a un cliente o abrirla con ESign desde Safari.

---

## Opción B · Desde este PC con `gh` (automático, requiere autorizar 2 permisos)

El PC ya tiene `gh` autenticado como **hypersex882**, pero el token actual **no tiene permisos** (`X-OAuth-Scopes` vacío), así que no puede crear repos ni lanzar workflows.

Si autorizas los permisos, el agente puede hacerlo todo por ti:

```powershell
gh auth refresh -h github.com -s repo,workflow
```

(abre el navegador y pide aprobar; luego el agente crea el repo privado, sube el proyecto, lanza el build y te deja la `.ipa` en `Proyect de 0`).

Verificación de permisos:

```powershell
gh api -i /user | Select-String 'X-OAuth-Scopes'
```

Debe mostrar `repo, workflow`.

---

## Opción C · Mac con Xcode

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OyeSiri.xcodeproj -scheme OyeSiri -configuration Release -sdk iphoneos \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/OyeSiri.app Payload/
zip -qry OyeSiri-0.1.0-unsigned.ipa Payload
```

---

## Qué esperar de esta primera IPA (P0)

- Es la app **con datos mock**: sirve para ver y aprobar el diseño y navegar por las 5 pestañas y las 13 hojas.
- **No necesita App Group** para arrancar (todavía no toca contenedores reales). Cualquier certificado de ESign/GBox sirve para esta fase.
- Para P1 (contenedores/parches reales) el perfil **sí** debe llevar el entitlement **App Groups** en iOS 26.7+/27.
- Bundle ID: `com.oyesiri.app` · Nombre visible: **OYE SIRI** · Versión `0.1.0` (build 1).
- Si ESign/GBox se queja del bundle ID, deja que lo reescriba (la app no depende de él en P0).
