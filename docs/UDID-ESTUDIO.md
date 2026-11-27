# Acceso por UDID (Estudio)

El dueño del Estudio puede exigir que cada cliente tenga su **UDID aprobado**
antes de abrir sesión. Así no se banea por IP ni se bloquea a clientes válidos.

## 1. El cliente saca su UDID

En la pantalla de acceso de OYE SIRI aparece la tarjeta **ACCESO AL ESTUDIO POR
UDID** con el identificador y un botón para copiarlo.

> iOS **no permite** leer el UDID de hardware a una app de terceros. OYE SIRI
> muestra el identificador persistente del dispositivo (IDFV guardado en
> Keychain). Es el mismo tipo de identificador que usaba la app original para
> licencias; sirve igual para aprobar clientes.

El cliente pulsa **Solicitar aprobación** (o te manda el UDID copiado).

## 2. El dueño lo aprueba

1. Entra en el Estudio como **owner**: <https://estudio.hypersexresellers.com>
2. Abre <https://estudio.hypersexresellers.com/udid>
3. Verás las solicitudes. Pulsa **Aprobar** en el UDID del cliente.
   - También puedes pegar un UDID a mano y pulsar **Añadir y aprobar**.
4. Si quieres exigir UDID para todos, pulsa **Activar exigencia**.
   - **Desactivado** (por defecto): las licencias entran sin exigir UDID.
   - **Activo**: solo entran licencias con UDID aprobado.

Un UDID pendiente o denegado devuelve un aviso claro, **no cuenta como fallo**
y **no banea la IP**.

## 3. El cliente entra

Con el UDID aprobado, el cliente introduce su licencia `Hyp-...` y entra normal.
Si la exigencia está activa y el UDID no está aprobado, verá:

- *“Tu UDID está pendiente de aprobación…”*
- *“Este UDID no está registrado…”*
- *“El dueño del Estudio denegó este UDID…”*

## Límites y buenas prácticas

- El UDID mostrado es estable por instalación (Keychain). Si el cliente borra
  todos los datos/Keychain o cambia de dispositivo, tendrá que pedir aprobación
  otra vez.
- La aprobación manual es la forma más segura para pocos clientes. Para cientos
  de clientes conviene automatizar la aprobación desde el panel o usar claves
  de licencia como hasta ahora.
- La app sigue pidiendo la licencia del panel. El UDID es una capa adicional
  para el Estudio, no sustituye la licencia.

## Servidor

- `POST /api/udid/request` — el cliente registra su UDID (queda pendiente).
- `GET /api/udid/status?udid=...` — estado (pending/approved/denied/unknown).
- `GET /udid` — página del owner para aprobar/denegar/exigir.
- `GET/POST /api/admin/udids` — API owner (requiere sesión owner + CSRF).
- Persistencia: `ipa-studio-server/state/udids.json`.
- Backup del cambio: `server.py.pre-udid-access-bak`.
