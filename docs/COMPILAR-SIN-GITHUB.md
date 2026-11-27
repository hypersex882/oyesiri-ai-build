# Compilar sin gastar minutos de GitHub

La app se compila sin firmar y se firma en el iPhone con ESign/GBox. Hay tres
formas de generar la IPA **sin coste**:

## Opción A · Codemagic (recomendada)

Codemagic da **500 minutos macOS gratis al mes**, sin tarjeta, y permite repos
privados.

1. Crea una cuenta en <https://codemagic.io> con tu GitHub.
2. Añade el repositorio `hypersex882/oyesiri-app` (privado).
3. Codemagic detecta `codemagic.yaml` (ya está en el repo). Pulsa **Start new build**.
4. Al terminar, descarga `OyeSiri-0.1.0-1-unsigned.ipa` desde *Artifacts*.

No hace falta configurar certificados: el workflow compila con
`CODE_SIGNING_ALLOWED=NO`. La firma se hace después con ESign/GBox.

## Opción B · Repo público temporal (GitHub Actions gratis)

GitHub Actions es **gratis en repositorios públicos** (runners estándar,
incluido macOS).

1. `Settings → General → Danger Zone → Change visibility → Public`.
2. Push o lanza el workflow `Build unsigned IPA`.
3. Descarga la IPA del artefacto.
4. Vuelve a poner el repo en **Private**.

Úsalo solo si no te importa que el código esté visible durante la compilación.
No hay secretos en el repo (las claves se validan en el servidor).

## Opción C · Esperar al reinicio de minutos

La cuota de GitHub Actions se reinicia al comenzar el ciclo de facturación
(normalmente el día 1). Mientras tanto no hay builds nuevos.

## Recomendaciones

- **Desactiva builds innecesarios**: el workflow de capturas del simulador
  consume una ejecución macOS completa; úsalo solo para QA visual.
- Pon un **límite de gasto de 0 $** en GitHub:
  `Settings → Billing → Spending limits → Actions → 0 $`.
- Compila por lotes: agrupa varios cambios en un solo push.
- El workflow de build tarda ~5-6 minutos; no lances uno por cada cambio menor.

## Compilar en tu propio Mac (si algún día tienes)

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project OyeSiri.xcodeproj -scheme OyeSiri \
  -configuration Release -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO
cd build/Build/Products/Release-iphoneos
mkdir -p Payload && cp -R OyeSiri.app Payload/
zip -qr OyeSiri-unsigned.ipa Payload
```
