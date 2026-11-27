# Publicar y compilar la IPA (automático)

Este script deja la app publicada en GitHub y descarga la `.ipa` sin firmar en
`C:\Users\andres\Proyectos\ios\Proyect de 0\`.

## Requisito: autorizar `gh` (una vez)

Doble clic en **`AUTORIZAR-GITHUB.cmd`** (está en `Proyect de 0`) o ejecuta:

```powershell
gh auth refresh -h github.com -s repo,workflow
```

Se abre el navegador: aprueba y vuelve. Comprueba con:

```powershell
gh api -i /user | Select-String 'X-Oauth-Scopes'
```

Debe aparecer `repo, workflow`.

## Ejecutar

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\publicar-y-compilar.ps1"
```

Opcional:

```powershell
.\scripts\publicar-y-compilar.ps1 -Repo "hypersex882/oyesiri-app" -Destino "C:\Users\andres\Proyectos\ios\Proyect de 0"
```

## Qué hace

1. Verifica que `gh` tenga scopes `repo` y `workflow` (si no, sale con aviso).
2. Inicializa git en la carpeta del proyecto y hace commit si hay cambios.
3. Crea el repo privado (o lo reutiliza) y sube `main`.
4. El push dispara el workflow **Build unsigned IPA**.
5. Espera al build (máx. 30 min) y muestra el estado.
   - Si falla: guarda el log en `Proyect de 0\_build-error.log`.
6. Si va bien: descarga el artefacto y copia
   **`OyeSiri-0.1.0-1-unsigned.ipa`** a `Proyect de 0`, mostrando su SHA-256.
7. La `.ipa` queda lista para **ESign/GBox** (ver `docs/FIRMA-ESIGN-GBOX.md`).

## Notas

- El repo es **privado** por defecto. Si quieres público: `-Public` (no implementado: usa `gh repo edit --visibility public`).
- Si el repo ya existe con contenido, el script hace `git push` y el workflow se ejecuta igualmente.
- No se suben certificados ni perfiles: la firma se hace en el iPhone.
