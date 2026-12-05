# JARVIS 0.10.27 (124) — una sola barra en Funciones

- **Una sola cabecera y un único «Atrás»** en Funciones: antes AppShell y el hub
  anidaban dos contenedores y aparecían dos barras («Atrás · Funciones» y
  «Atrás · Dispositivo»).
- La barra es ahora única y dinámica: en el hub pone **Funciones** y cierra;
  dentro de Dispositivo/Diagnóstico/Limpiador/Probador pone el nombre de la
  pantalla y «Atrás» vuelve al hub.
- Se eliminan los modificadores de navegación muertos (`navigationTitle`,
  `toolbar`, `navigationBarBackButtonHidden`) de las pantallas internas y el
  hueco inferior de 108 pt que reservaba la tab bar (ahora está oculta), así
  que el contenido usa la pantalla completa.
- Se mantiene el selector de scroll solo vertical (sin arrastre lateral) de la
  0.10.26.

## Build
- `MARKETING_VERSION = 0.10.27`, `CURRENT_PROJECT_VERSION = 124`.
