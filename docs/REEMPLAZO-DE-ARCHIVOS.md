# Reemplazo de archivos (0.4.5)

Herramienta real de **Funciones → Reemplazo de archivos**: sustituye (o borra)
un archivo dentro del contenedor de una app instalada, con **copia de seguridad
verificada** y **registro persistente** del que se puede restaurar. Es la
versión JARVIS de la pantalla «File Replace» de 3106 3.2.8, adaptada al motor y
al diseño de JARVIS.

## Qué puede hacer

- Elegir app del **catálogo real de contenedores** (`MCM` / índice `worse_query`
  / metadata), navegar sus carpetas y elegir un archivo.
- **Reemplazarlo** por un archivo local (selector de Documentos) con:
  - copia del original **opcional pero activada por defecto**;
  - verificación SHA-256 del contenido escrito (si no coincide, se revierte);
  - backup verificado en `Documents/JARVIS/FileReplaceBackups/`;
  - entrada en el **registro** persistente (`FileReplaceLog.plist`, máx. 200).
- **Crear** un archivo nuevo en una ruta del contenedor.
- **Borrar** un archivo (con copia de seguridad obligatoria).
- **Restaurar** cualquier entrada del registro: el archivo actual se aparta a
  `.pre-restore-<ms>-<nombre>` (recuperable, nunca se borra directamente) y se
  copia el backup; para bases SQLite se neutralizan `-wal`/`-shm` para que no
  se reproduzca el estado antiguo.
- Guardar **presets** de app + ruta (`FileReplacePresets.plist`, máx. 50).
- **Exportar** el archivo actual a la hoja de compartir.

## Seguridad

- **Rutas protegidas** (idénticas a 3106): `com.apple.mobilegestalt.plist`,
  `cloudconfigurationdetails.plist`, `keychain-2.db`, `truststore.sqlite3` y los
  prefijos `/system`, `/private/preboot`, `/usr`, `/bin`, `/sbin`, `/dev`,
  `/var/keychains`, `/private/var/keychains`, `/var/db`, `/private/var/db`,
  `/var/MobileAsset`. Se validan en el servicio, no solo en la UI.
- **Contención fail-closed**: el destino se reconstruye a partir del contenedor
  resuelto y se exige que quede dentro; si el contenedor no se puede verificar,
  no se opera.
- **Sin symlinks**: se rechazan en los ancestros y en el destino.
- Todo el bloque (comprobar, copiar, escribir, verificar) va dentro del
  **grant** del contenedor y del directorio padre, con un reintento ante
  `EPERM/EACCES`.
- Escritura con `SafeFileWriter` (in-place verificado) y relectura SHA-256; si
  la verificación falla se restaura la copia previa.
- Nunca se escribe con el motor en estado no soportado.

## Límites

- Tamaño máximo del archivo sustituto: **64 MB**.
- No sustituye la función de paquetes `.3106` (esa es transaccional y con
  journal); esta herramienta es para soporte manual y cambios puntuales.
- Restaurar una entrada de una app **reinstalada** falla (el contenedor cambió)
  en vez de escribir en un contenedor obsoleto.

## Cómo se usa

1. Funciones → **Reemplazo de archivos**.
2. Elige la app (p. ej. Free Fire) → navega hasta el archivo.
3. Elige el archivo sustituto con el selector.
4. Deja «Guardar copia del original» activado y confirma.
5. Para volver atrás: sección **Registros** → «Restaurar».

> Cerrar el juego antes de reemplazar. Modificar archivos de un juego puede
> violar sus términos de servicio y provocar bloqueos de cuenta: usa una cuenta
> desechable.
