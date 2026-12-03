# JARVIS 0.10.7 (build 104)

Ajustes de interfaz pedidos tras revisar la app:

- **Skins**: la fila de categorías del catálogo (PELO, CAMISETA, PANTALÓN…)
  ya **no se desliza de lado a lado**. Ahora se reparte automáticamente en
  varias filas (`FlowLayout`), sin desplazamiento horizontal.
- **Dispositivo**: se elimina el **arrastre de pantalla completa** (gesto de
  volver de iOS 18). El bloqueo ahora es global (`PopGestureLock`): recorre los
  `UINavigationController`, desactiva el gesto de borde y el de contenido, y se
  reaplica al navegar/cambiar de pestaña. En las pantallas empujadas se sigue
  usando el botón **«Atrás»** explícito.
- Sin cambios en licencias, Skins 3D ni el resto de funciones.
- Incluye el trabajo que ya estaba en `main` (Aim/Holo: combinación E+B y
  feedback de bloqueos).
