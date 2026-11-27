# Acceso al Estudio por UDID (modo empresa)

Flujo oficial de OYE SIRI:

1. El cliente introduce su **licencia `Hyp-...`**.
2. Al validarla, la app muestra el **paso 2: UDID**.
3. El cliente pulsa el botón pequeño **Obtener UDID**, que abre
   <https://udid.tech/> en Safari. Instala el perfil, copia su UDID real y
   vuelve a la app.
4. Pega el UDID en el campo (tiene botón de pegar, borrar con la X y admite
   teclado/portapapeles).
5. Pulsa **Verificar y entrar**. El UDID queda registrado como **pendiente**.
6. El dueño del Estudio entra como **owner** en
   <https://estudio.hypersexresellers.com/#estudio>, abre **Administración** en
   la barra lateral y usa la tarjeta **Acceso por UDID** para aprobar o
   rechazar. También sigue disponible <https://estudio.hypersexresellers.com/udid>.
7. Opcional: activa **Exigir UDID aprobado**. Con la exigencia activa, solo
   licencias con UDID aprobado abren sesión en el Estudio.
8. El cliente vuelve a pulsar **Verificar y entrar** (o **Comprobar
   aprobación**) y entra.

## Detalles

- El UDID que se pide es el real del iPhone obtenido en **udid.tech**; la app
  no lo inventa ni lo deriva.
- El campo permite **pegar**, **borrar** y editar libremente hasta validar.
- Un UDID pendiente o denegado **no cuenta como fallo ni banea la IP**; la app
  muestra el estado.
- La licencia del panel se sigue validando siempre; el UDID es la capa de
  aprobación del Estudio.
- Si la exigencia está desactivada (por defecto), la licencia entra aunque el
  UDID esté pendiente. Actívala cuando quieras control total.

## Owner

- Integrado en el Estudio: **Administración → Dispositivos por UDID**
  (requiere sesión owner). Incluye métricas, filtros, búsqueda, copiar,
  aprobar/rechazar/borrar con confirmación, añadir manual y badge de
  pendientes en la barra lateral. También existe la página directa `/udid`.
- Puede aprobar, denegar, borrar o añadir un UDID a mano.
- Botón **Activar exigencia** / **Desactivar exigencia**.
- Persistencia: `ipa-studio-server/state/udids.json`.
- API: `POST /api/udid/request`, `GET /api/udid/status`,
  `GET/POST /api/admin/udids`.
- Backup del cambio de servidor: `server.py.pre-udid-access-bak`.

## Recomendaciones

- Con muchos clientes, deja la exigencia activada y aprueba desde `/udid`.
- Los clientes deben usar el UDID del iPhone en el que entrarán al Estudio;
  si cambian de dispositivo, deben pedir aprobación del nuevo UDID.
- No compartas la página `/udid`: solo funciona con tu sesión de owner.
