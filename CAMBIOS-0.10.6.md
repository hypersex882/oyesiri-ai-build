# JARVIS 0.10.6 (build 103)

Nueva familia de licencias **`Jrv-`** para JARVIS, separada de las `Hyp-` de la
app de referencia.

- **Formato nuevo**: las licencias de JARVIS comienzan por `Jrv-` seguido de 16
  caracteres hex (`Jrv-748963EA10439026`). Las claves `Hyp-` antiguas siguen
  siendo válidas en JARVIS para no dejar fuera a los clientes actuales.
- **Validación en el servidor Estudio**: las claves `Jrv-` se validan contra el
  endpoint nuevo `/jarvis/validate` del worker de licencias (familia "6"
  JARVIS); las `Hyp-` siguen por su ruta de siempre.
- **Separación de apps**: las claves `Jrv-` NO se aceptan en la app de
  referencia (`/validate` devuelve 404) y las `Hyp-` no se aceptan en el
  endpoint JARVIS. Cada app tiene su familia.
- **Creadas desde el panel**: en el panel de licencias
  (hypersexresellers.com → Licencias → Crear) aparece la app **JARVIS** y las
  claves se generan automáticamente como `Jrv-...`.
- Formato aceptado en la app: `Jrv-` o `Hyp-` + 8-32 caracteres alfanuméricos,
  sin distinguir mayúsculas/minúsculas al escribirlas.
- El resto de la app (Skins, Aim, Probador, parches) no cambia.
