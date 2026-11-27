# Simulador · capturas automáticas de la app

Workflow: **Simulator screenshots** (`.github/workflows/simulator-screens.yml`).

## Qué hace

1. Compila la app para el **simulador de iOS** (Debug, `iphonesimulator`).
2. Arranca un **iPhone 16** virtual en el runner de macOS.
3. Instala la app y la lanza con argumentos de captura:
   - `-demoSession` → entra sin login (sesión demo).
   - `-startTab home|files|patches|wallpapers|settings` → pestaña inicial.
4. Hace capturas con `xcrun simctl io screenshot`:
   - `login.png` (pantalla de acceso real, sin args)
   - `home.png`, `files.png`, `patches.png`, `wallpapers.png`, `settings.png`
5. Recoge el log de la app (`sim-log.txt`) y sube todo como artefacto
   `oyesiri-simulator-screenshots`.

## Cómo lanzarlo

GitHub → **Actions → Simulator screenshots → Run workflow**, o:

```bash
gh workflow run simulator-screens.yml -R hypersex882/oyesiri-app --ref main
```

Las capturas se descargan en `_qa-sim/` del workspace durante la sesión.

## Limitaciones

- El simulador no reproduce las APIs privadas ni el App Group real (P0 es mock, no importa).
- La hoja de importar foto (`PhotosPicker`) puede comportarse distinto que en el iPhone real.
- Las capturas usan la barra de estado forzada a 9:41 y batería 100 % para que salgan limpias.
