# JARVIS 0.8.3 (build 81)

- **FIX CRÍTICO del preview 3D**: el loader GLB leía el tipo de chunk en `offset+8`
  (cabecera GLB = length+type); rechazaba TODOS los modelos con "chunk JSON no válido".
  Ahora lee en `offset+4` → el outfit real se renderiza.
- Se mantiene el reporte de fallo (`ff_glb_load_failed`) por si apareciera otro caso.
- Preview parcial con chip PARCIAL; sin cartel 2D.
