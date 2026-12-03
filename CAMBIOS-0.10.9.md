# JARVIS 0.10.9 (build 106)

Corrección definitiva del arrastre lateral (3ª vuelta; en iOS 26 el gesto del
`NavigationStack` seguía activo aunque se desactivaran sus recognizers).

- **Funciones ya no usa `NavigationStack`**. Dispositivo, Diagnóstico,
  Limpiador, Estadísticas y Probador se muestran como una **capa interna** de
  la pestaña (`FuncionesDetailContainer`) con su barra «‹ Atrás» propia.
- Al no existir controlador de navegación **no hay gesto de "volver"**: la
  pantalla no se puede arrastrar de lado a lado en ninguna pestaña.
- Se elimina `InteractivePopDisabled` y el bloqueo por recognizers (ya no hace
  falta); el cambio es estructural, no un parche de gestos.
- Skins mantiene las categorías en varias filas fijas.
- Sin cambios en licencias Jrv-, auto-aprobado de UDID ni en el resto.
