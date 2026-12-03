# JARVIS 0.10.12 (build 109)

Corrección del acceso en iOS 26.5: la sonda de `bad_query` (motor A) puede
fallar en builds donde Apple ya lo parcheó, aunque la matriz lo marque como
soportado. En ese caso la app no podía escribir los parches (el Holo no se
aplicaba y la sonda del Diagnóstico salía FALLA).

- Se añade una **sonda directa de bad_query** al elegir backend.
- Si `bad_query` falla y la firma tiene **App Group**, la app pasa
  automáticamente a **`worse_query` (motor B)**, que cubre 26.0–26.7.2.
- En dispositivos donde `bad_query` sí funciona no cambia nada.
- El Diagnóstico mostrará el backend real que quedó activo (motor A o B).
- Sin cambios en Aim/Holo/Skins ni en licencias.
