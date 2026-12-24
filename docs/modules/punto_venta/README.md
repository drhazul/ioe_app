# Punto de venta (front)

Retiro parcial usa PV_CAJAS → retiros. Consulta y catálogo requieren R, alta R+C, edición de detalles, efectivo, cancelación y finalización R+U, quitar detalle R+D. La API valida la sede del operador frente al alcance efectivo y conserva OPV en los procedimientos. DAT_RET_CTR_SVR no almacena SUC, por lo que no certifica la sede histórica del retiro. Las 15 rutas de tablas datretctrsvr, datretdetsvr y datretdetefecsvr exigen ACCESO_TOTAL explícito. En desarrollo los grupos 2003, 4003 y 6003 tienen D en las once relaciones de PV_CAJAS, incluidas las formas de pago. Se conservan las restricciones operativas y la consulta contextual de artículos.

> C01 retirado de master productivo el 2026-11-05; desarrollo preservado en feature/lealtad-c01-preservado-20261105. Fechas comerciales se presentan sin convertir zona del dispositivo.

- C01 (2026-10-23): acción de panel **Consultar lealtad** y botón **Volver a consultar** usan folio persistido; no generan otra cotización. Error seguro `LEALTAD_*` conserva estado desconocido. Recepción C01 acotada a 45 s. FCN se convierte a hora local antes de extraer día/mes/año; no hay reparación SQL.

## Créditos PS: consumidor integrado en desarrollo (2026-10-20)

Engrane ADMIN ROL 1 en Empresas abre configuración de créditos con alcance empresa/sucursal, herencia null, versiones y valores efectivos. Captura CR muestra saldo/regla, propone total para una línea con cantidad 1 y conserva cuatro decimales. API prevalida antes de procesar; SQL confirma fecha sólo al saldo cero. Análisis limpio, 27 pruebas y hot reload; UAT real pendiente. Debug usa API_BASE_URL_DEV explícito; no iniciar API normal con .env productivo. Contrato canónico: `ioe-api/docs/modules/punto_venta/CREDITOS_CONFIG_DESARROLLO.md` en workspace.

Regla definitiva: FCNPGOCRED se fija al liquidar sólo si estaba NULL y conserva valor después de devoluciones parciales/totales o nuevos pagos. Representa hecho histórico, no saldo vigente. No agregar limpieza/reconciliación de fecha por reapertura; corrección SQL ya aplicada en desarrollo y probada.

## Fecha de proceso de folios y operaciones (2026-10-15)

La UI recibe de API folios CP/CA/VF y timestamps de cierre/devolución calculados en hora local de México. Fechas de negocio editables conservan valor capturado y contrato Flutter no cambia. El SQL preventivo ya se aplicó en `.40` el 2026-10-16; el fix API está en `074ee21`. La publicación API/App conjunta, postflight de runtime y UAT siguen pendientes; no se modifican folios históricos.

Navega solo a otros README/AGENTS cuando la tarea lo requiera para evitar cargar contexto innecesario.

Enlaces relacionados:
- README principal del frontend: `README.md`
- AGENTS principal del frontend: `AGENTS.md`
- AGENTS de este módulo: `docs/modules/punto_venta/AGENTS.md`
- Otros módulos vinculados: `docs/modules/base_modulos/README.md`, `docs/modules/core_seguridad/README.md`, `docs/modules/ordenes_trabajo/README.md`

## Facturación: edición fiscal de cliente (2026-04-06)
- Pantallas:
- `lib/features/modulos/facturacion/factura_mtto_cliente_page.dart`
- `lib/features/modulos/facturacion/facturacion_page.dart` (diálogo `Edición de datos fiscales del cliente`)
- Desde validación (2026-07-30), `facturacion_page.dart` envía `PATCH /facturacion/:idFol/cliente-fiscal`; mantenimiento general conserva `PATCH /factclientshp/:id`.
- Regla UI:
- al guardar edición fiscal no se envía `SUC` en payload; la sucursal del cliente se conserva del registro original.

## Gestión de promociones y descuentos (2026-05-09)
- Ruta UI:
- `/promociones` (principal desde Home con módulo `PV_PROMO_GES`)
- `/punto-venta/promociones` (compatibilidad por redirect)
- Archivos frontend:
- `lib/features/modulos/punto_venta/promociones/promociones_page.dart`
- `lib/features/modulos/punto_venta/promociones/promociones_api.dart`
- `lib/features/modulos/punto_venta/promociones/promociones_models.dart`
- `lib/features/modulos/punto_venta/promociones/promociones_providers.dart`
- Estado Ola99 (2026-12-19): `PromocionesPage` exige R de `effectiveFrontCrudPermissionProvider(PV_PROMO_GES, promociones)` antes de cargar providers. C habilita crear; U editar/ordenar; D inactivar; configuración requiere C+U. El borrado físico también requiere `AuthState.isAdmin`; API mantiene autoridad final.
- Integración en navegación:
- `lib/core/router.dart` expone ruta principal `/promociones` y redirect desde `/punto-venta/promociones`.
- `lib/features/home/home_page.dart` mapea `PV_PROMO_GES` hacia `/promociones`.
- Alcance UI inicial:
- CRUD de cabecera promo (`PROMO_CAB`).
- gestión de criterios (`PROMO_REGLA_CRITERIO`).
- gestión de beneficios (`PROMO_REGLA_BENEFICIO`).

## Estado de Cajón OPV (nuevo flujo 2026-03)
- Ruta:
- `/estado-cajon`
- Archivos frontend:
- `lib/features/modulos/estado_cajon/app/estado_cajon_page.dart`
- `lib/features/modulos/estado_cajon/app/estado_cajon_api.dart`
- `lib/features/modulos/estado_cajon/app/estado_cajon_models.dart`
- `lib/features/modulos/estado_cajon/app/estado_cajon_providers.dart`
- Integración de navegación:
- `lib/core/router.dart` registra `/estado-cajon`.
- `lib/features/home/home_page.dart` mapea módulo/código hacia `/estado-cajon`.
- `lib/features/modulos/punto_venta/punto_venta_home_page.dart` expone card `Estado de cajon`.
- Endpoints usados:
- `POST /cajon-estado/autorizar`
- `GET /cajon-estado/resumen?fecha=YYYY-MM-DD`
- Flujo UI:
- al entrar, la pantalla solicita autorización de supervisor (password).
- si autoriza, consulta resumen por fecha del día (o fecha elegida) y no muestra botón manual de reautorización.
- renderiza tabla por forma con columnas `FORM | IMPT | IMPR | IMPE | DIFD`.
- `IMPE` se muestra como `-` cuando llega `null`.
- pie de tabla calcula totales de `IMPT`, `IMPR` y `DIFD`.
- usa provider de fecha (`estadoCajonFechaProvider`) y provider async de resumen (`estadoCajonResumenProvider`).
- al salir de `/estado-cajon`, la sesión de autorización se limpia y al reingresar vuelve a pedir contraseña.
- aplica mounted-checks después de `await` (`if (!mounted) return;`) en flujo de diálogo/autorización.

## Cambio de forma de pago (2026-06-18)
- Ruta UI:
- `/cambio-forma-pago/auth`
- `/cambio-forma-pago`
- Archivos frontend:
- `lib/features/modulos/cambio_forma_pago/cambio_forma_pago_auth_page.dart`
- `lib/features/modulos/cambio_forma_pago/cambio_forma_pago_panel_page.dart`
- `lib/features/modulos/cambio_forma_pago/cambio_forma_pago_api.dart`
- `lib/features/modulos/cambio_forma_pago/cambio_forma_pago_models.dart`
- `lib/features/modulos/cambio_forma_pago/cambio_forma_pago_providers.dart`
- Regla funcional:
- el cambio de forma sigue requiriendo supervisor `SUPERPV`.
- si el folio tiene `REQF=1` y `AUT=VF`, backend re-sincroniza `FAC_SVR_SHAP/FACT_TICKET_SHP` con `sp_fact_sync_folio_vf`; si el primer intento no aplica, reintenta con `FORCE=1`.
- la UI muestra trazabilidad `facturacionSync` en el aviso de confirmación.
- para admin, el panel agrega filtros en cascada `Sucursal` -> `OPV`; la consulta diaria acepta `suc/opv` y solo ese contexto puede operar filas de otras sucursales/OPV junto con `SUPERPV`.

## Pago de Servicios (nuevo flujo 2026-03)
- Rutas:
- `/ps` (panel)
- `/ps/:idFol` (detalle)
- `/ps/:idFol/pago` (pago/cierre + salida)
- Archivos frontend:
- `lib/features/modulos/pagos_servicios/ps_panel_page.dart`
- `lib/features/modulos/pagos_servicios/ps_detalle_page.dart`
- `lib/features/modulos/pagos_servicios/ps_pago_page.dart`
- `lib/features/modulos/pagos_servicios/ps_api.dart`
- `lib/features/modulos/pagos_servicios/ps_models.dart`
- `lib/features/modulos/pagos_servicios/ps_providers.dart`
- Providers:
- `psFoliosProvider`
- `psDetalleProvider(idFol)`
- `psAdeudosProvider(client)`
- `psPagoSummaryProvider(idFol)`
- `psFormasPagoProvider(idFol)`
- `psSelectedArtProvider`
- Endpoints usados:
- `GET /ps/folios`, `POST /ps/folios`, `GET /ps/folios/:idFol`
- `PUT /ps/folios/:idFol/cliente`
- `POST /ps/folios/:idFol/ticket/service`
- `GET /ps/clientes/:client/adeudos`
- `GET /ps/clientes/:client/adeudos/:idFol/detalle`
- `POST /ps/folios/:idFol/ticket/reference/folio`
- `POST /ps/folios/:idFol/ticket/reference/gasto`
- `PUT /ps/folios/:idFol/ticket/pvta`
- `DELETE /ps/folios/:idFol/ticket/line`
- `POST /ps/folios/:idFol/procesar`
- `POST /ps/folios/:idFol/formas-pago`
- `DELETE /ps/folios/:idFol/formas-pago/:idF`
- Incidente PS (2026-07-24): frontend conserva cada cheque con su importe individual; el folio `DF01-20260723-VF-0022` se corrigió en backend/BD porque `IMPD` duplicaba el total por comprobante.
- Nota de origen (2026-03-31): cuando la relación consultada procede de `CA` y el pago final se realiza con alguna forma diferente de `EFECTIVO`, el backend genera el folio visible final como `VF`, de modo que el ticket refleja la forma de pago utilizada; los folios que ya son `VF` mantienen su origen habitual.
- Corrección de liquidación (2026-03-30): el backend suma todos los registros de `DAT_CTRL_CTAS` que comparten el mismo concepto antes de validar el `PVTA`, lo que permite pagar diferencias de taller aunque el adeudo esté dividido en varias filas del mismo concepto.
- `GET /ps/folios/:idFol/formas-pago/summary`
- `POST /ps/folios/:idFol/finalizar`
- `PATCH /pvctrfolasvr/:idfol`
- Reglas UI:
- flujo panel -> detalle -> pago, con captura de `PVTA` por línea y asignación de referencia por `ART` seleccionado.
- botón `Seleccione Cliente` abre modal y actualiza cliente del folio por `PUT /ps/folios/:idFol/cliente`; queda bloqueado cuando el ticket ya tiene líneas.
- `Seleccione Cliente` usa `GET /factclientshp` con filtro local por `header.suc`; en modo admin multi-sucursal el backend no debe limitar la lista a `user.suc`.
- en detalle, el backend valida `PVTA` por adeudo usando `DAT_CTRL_CTAS` (misma fuente de adeudos) y no permite captura sin `ORD`.
- en detalle, el resumen de adeudos usa `DAT_CTRL_CTAS` agrupado por `CLIENT + IDFOL` con filtro `SUM(IMPT) <> 0`.
- en detalle, `Procesar servicio` se movió al AppBar.
- en detalle, al agregar servicios `AD/AP/CR` se exige cliente seleccionado (`CLIEN != 1`); si no, la UI bloquea el alta y muestra `Seleccione Cliente`.
- en detalle, el backend valida la misma regla (`AD/AP/CR` con `CLIEN > 1`) y rechaza API directa con `Seleccione Cliente`.
- en detalle, cuando `ESTA IN ('PAGADO','CERRADO_PS','TRANSMITIR')` se bloquea toda la pantalla (sin edición/selección), quedando activos solo `Procesar servicio` y el regreso del AppBar.
- en detalle/adeudos, cada renglón incluye botón `Ver registros` para abrir un popup tabular (listado por columnas) con todos los movimientos de `DAT_CTRL_CTAS` del `IDFOL` seleccionado.
- en detalle/adeudos (2026-05-06), los botones `Ver registros` y `Asignar referencia` se muestran en una sola línea para prevenir traslape visual.
- en pago, la vista usa dos contenedores (resumen y formas); el botón `Agregar` está dentro de `Formas de pago` y abre modal emergente para capturar `Forma/Importe/Autorización`.
- el modal de formas PS usa catálogo dinámico `DAT_FORM` (`GET /dat-form/consulta/PV_CAJAS`, con R contextual) y la regla de referencia igual a cotizaciones (`TARJETA/TARJETA CREDITO/CHEQUE/TRANSFERENCIA/DEPOSITO 3RO`).
- en pago, el dropdown del modal no muestra `CREDITO` ni `DEUDOR`.
- en pago, para formas no `EFECTIVO`, `Autorización/referencia` no es editable y se captura reutilizando `ref_detalle_page.dart` (`Generar/Asignar referencia`).
- en pago, una forma distinta de `EFECTIVO` no puede superar el restante por pagar (`total - pagado`), validado en modal y nuevamente antes de enviar al API.
- en pago, formas distintas de `EFECTIVO` exigen autorización/referencia.
- en pago (2026-03): los botones `Finalizar Pago de servicio` e `Imprimir ticket` se muestran fuera de contenedor y a ancho completo de la página.
- en pago, al cubrir total se habilita `Finalizar Pago de servicio`; este botón envía el lote local a `POST /ps/folios/:idFol/finalizar` para insertar `PV_CTR_FOL_FORM` (`IMPP/IMPC/IMPD/AUT`) y generar `DAT_CTRL_CTAS` antes de fijar `ESTA='PAGADO'`.
- política de fecha de finalización PS (2026-03): backend toma la fecha actual del sistema al finalizar para `PV_CTR_FOL_FORM.FCN`, `PV_CTR_FOL_ASVR.FCNM` y movimientos `DAT_CTRL_CTAS` del cierre.
- en pago, al generar `DAT_CTRL_CTAS`, el backend toma `CLSD` desde `DAT_CMOV.CMOV` filtrando `RELACION=<servicio>` y `TIPO='ABONO'`; si no encuentra mapeo, rechaza el cierre.
- en pago, el AppBar usa flecha mientras no está `PAGADO`; al quedar `PAGADO` (o al abrir un folio `PAGADO` desde panel) cambia a candado y habilita la salida a `CERRADO_PS`.
- compatibilidad PS (2026-04): la UI mantiene lectura de `TRANSMITIR` como estado cerrado legacy para folios históricos, pero el cierre operativo vigente usa `CERRADO_PS`.
- en pago, el botón secundario es `Imprimir ticket` (sustituye `Regresar a detalle`).
- en impresión de ticket PS (2026-03): cuando existe al menos una forma distinta de `EFECTIVO`, el PDF agrega al final un bloque `SOPORTE RECEPCION PAGO` (voucher) con `FORM`, `IMPD`, `AUT o REF`, `AUT`, datos de cliente y folio.
- en impresión de ticket PS (2026-05-22): el campo `IMPD` del voucher usa el importe del comprobante (`forma.impp`) y no el total de la operación; corrige escenarios con múltiples comprobantes en una transacción.
- en impresión de ticket PS (2026-03): el voucher agrega espacio en blanco para firma y renglón `Firma cliente` después de `FCN`.
- en impresión de ticket PS (2026-03): el voucher se genera en un segundo PDF; al cerrar la vista previa del ticket principal, la app solicita confirmación y luego abre la vista previa del voucher.
- en impresión de ticket PS (2026-03): se agrega línea de recorte entre `RESUMEN DE ORDS` y `ORDS`; `GRACIAS POR SU CONFIANZA` se imprime después de `RESUMEN DE ORDS` y antes del recorte hacia `ORDS`.
- en impresión de ticket PS (2026-03-04): se retira del PDF el bloque detallado `ORDS` (barcode `CODE39` + tabla `JOB/ESF/CIL/EJE`); se conserva `RESUMEN DE ORDS` y vouchers. El diseño retirado queda respaldado en `lib/features/modulos/taller/etiqueta/ticket_ords_legacy_layout.dart`.
- en impresión de ticket PS (2026-03): se homologó el formato con cotizaciones/devoluciones usando bloques `DETALLE`, `TOTALES`, `FORMAS`, `TRANSACCION`, `RESUMEN DE ORDS`, `ORDS` (barcode `CODE39` + tabla `JOB/ESF/CIL/EJE`) y vouchers para formas no `EFECTIVO`.
- en panel, folios PS en estado `PAGADO` abren directo la página de pago (`/ps/:idFol/pago`).
- en panel PS, `CERRADO_PS` no se lista (el listado operativo sigue en `PENDIENTE`, `EDITANDO`, `PAGADO`).
- compatibilidad backend PS (2026-03): `sql/sp_ps_module_create.sql` crea/siembra `PV_TIPO_ESTA` para resolver alta de servicio cuando faltaba ese catálogo.
- compatibilidad backend PS (2026-03): consulta de adeudos acepta `CLIENT` grande (`BIGINT`) para evitar fallos de conversión por IDs altos.
- detalle PS (2026-03): el panel muestra `Adeudos` solo si el ticket contiene `AD/AP/CR`; muestra `Referencias de gasto` solo si contiene `DG/DC`.
- adeudos PS (2026-03): cuando `adeudosRes` llega vacío, la UI usa `adeudosR` para no ocultar resultados válidos de `DAT_CTRL_CTAS`.
- Referencia de error corregido (2026-03-03): al asignar adeudo en detalle PS se observó `400` con `No existe DAT_CTRL_CTAS_RES para validar referencia de folio`; backend se depuró para resolver la referencia directamente desde `DAT_CTRL_CTAS`.
- Regla vigente (2026-03-03): al usar el mismo adeudo en otra línea del ticket PS, backend devuelve `400` con `La referencia ya fue asignada a otra linea del ticket`.
- Regla origen PS (2026-03-21): la primera referencia ligada en detalle define `ORIGEN_AUT` del folio (`CA`/`VF`); si el ticket aún no tiene referencias, backend permite adoptar ese origen inicial. Cuando ya existen referencias ligadas, se conserva el origen y se bloquea la mezcla `CA`/`VF`.
- Corrección backend (2026-03-03): la validación de referencia/importe en PS consolida adeudo por `IDFOL/NDOC + RELACION` antes de validar, evitando falsos `400 La referencia seleccionada no tiene adeudo pendiente` cuando un folio mezcla cargos y abonos en `DAT_CTRL_CTAS`.
- Regla backend AD/AP/CR (2026-03-03): al editar `PVTA`, API bloquea importes por línea mayores a la deuda del folio referenciado y también bloquea sobreaplicación acumulada por `ORD` entre líneas `AD/AP/CR`.
- Referencia de error corregido (2026-03-03): al agregar forma PS se observaba `No existe tabla PV_CTR_FOL_FORMTMP`; backend usa fallback a `PV_CTR_FOL_FORM` y la UI de pago PS usa flujo de formas basado en `DAT_FORM` como cotizaciones.
- Referencia de error corregido (2026-03-03): al abrir detalle PS se observó `400` desde API con `Invalid object name 'dbo.PV_TICKET_LOG_SVR'.`; backend y script SQL se alinearon para usar exclusivamente `dbo.PV_TICKET_LOG`.

## Retiros Parciales (nuevo flujo 2026-03)
- Rutas:
- `/retiros` (panel)
- `/retiros/:idret` (detalle)
- `/retiros/efectivo/:idfor` (denominaciones)
- Archivos frontend:
- `lib/features/modulos/retiros/retiros_panel_page.dart`
- `lib/features/modulos/retiros/retiro_detalle_page.dart`
- `lib/features/modulos/retiros/retiro_efectivo_page.dart`
- `lib/features/modulos/retiros/retiros_api.dart`
- `lib/features/modulos/retiros/retiros_models.dart`
- `lib/features/modulos/retiros/retiros_providers.dart`
- Integración de navegación:
- `lib/core/router.dart` registra las rutas `/retiros/*`.
- `lib/features/home/home_page.dart` mapea códigos/nombres de módulo de retiro hacia `/retiros`.
- `lib/features/modulos/punto_venta/punto_venta_home_page.dart` conecta tarjeta `Retiro parcial` a `/retiros`.
- Endpoints usados:
- `POST /retiros`
- `GET /retiros/today`
- `GET /retiros/:idret`
- `POST /retiros/:idret/detalles`
- `PUT /retiros/detalles/:idfor/efectivo`
- `DELETE /retiros/detalles/:idfor`
- `POST /retiros/:idret/finalize`
- `POST /retiros/:idret/cancel`
- `GET /catalogos/formas-retiro`
- Reglas UI:
- panel muestra retiros del día y permite crear/cancelar retiros `ABIERTO`.
- detalle permite agregar formas (catálogo deduplicado) y finalizar retiro.
- para `EFECTIVO`, la captura de importe se hace por denominaciones y no por `IMPF` directo.
- detalle de efectivo acepta `CTDA` decimal (incluida morralla en denominación `1`) y guarda en batch.

## Flujo de alta de cotizacion (panel)
- Pantalla: `lib/features/modulos/punto_venta/cotizaciones/cotizaciones_page.dart`.
- Al presionar `Agregar`:
- primero se confirma la creacion de nueva cotizacion.
- si se confirma, se abre modal de busqueda/seleccion de cliente.
- La seleccion de cliente se limita a la sucursal activa del panel (si es admin usa `SUC` seleccionada; en no-admin usa `SUC` del JWT).
- Compatibilidad admin multi-sucursal (2026-04-06): cuando `admin` cambia `SUC/OPV` en panel de cotizaciones, la carga de clientes usa `GET /factclientshp?suc=<SUC>` para devolver únicamente clientes de la sucursal elegida.
- Secuencia API:
- `GET /factclientshp?suc=<SUC>` para cargar catálogo de clientes de la sucursal activa.
- `POST /pvctrfolasvr/auto` para crear folio (`admin` envía `SUC/OPV` seleccionados; no-admin conserva contexto JWT).
- `PATCH /pvctrfolasvr/:idfol` para asignar `CLIEN` al folio creado.
- Correccion de integracion (2026-02): cuando `CLIEN` supera el rango `int32`, backend trata `PV_CTR_FOL_ASVR.CLIEN` como `float` para evitar error `500` al asignar cliente en este flujo.

## Recompensas C01: participación de cliente en cotizaciones

- Después de asignar el cliente al folio, Flutter consulta `GET /pv/cotizaciones/:idfol/lealtad/participacion`.
- La pantalla informa si participa, no participa o si no se pudo confirmar. El fallo de consulta no revierte ni bloquea la cotización.
- C01 no muestra saldo disponible, no implica permiso de gasto ni agrega forma de pago o movimiento. La consulta y sus credenciales permanecen en backend IOE.

## Edicion de precio en detalle de cotizacion
- Pantalla: `lib/features/modulos/punto_venta/cotizaciones/detalle_cot/detalle_cot_page.dart`.
- Cabecera de detalle: se ocultan `IDFOLINICIAL`, `AUT`, `ESTA` y `ORIGEN_AUT`; se conserva contexto visible con `Sucursal`, `Cotizacion`, `Fecha`, `Nombre OPV`, `N Cliente` y `Nombre Cliente`.
- Interaccion: doble clic en columna `PVTA` del renglón agregado al ticket.
- Regla de autorizacion:
- usuario `SUPERPV` (supervisor) edita directo precio.
- la UI envia `PATCH /pvticketlog/:id/precio` sin `AUTH_PASSWORD`; backend determina si el solicitante ya es `SUPERPV`.
- si backend responde que requiere autorizacion `SUPERPV` (`403`), la UI solicita contraseña supervisor, la prevalida y reintenta el `PATCH` con `AUTH_PASSWORD`.
- si la contraseña no coincide con un `SUPERPV` activo, no se aplica el cambio de precio.
- Endpoint usado:
- `PATCH /pvticketlog/:id/precio` con `PVTA` y `AUTH_PASSWORD` cuando aplica.
- `POST /pvticketlog/precio/authorize` para validar contraseña `SUPERPV` cuando backend exige autorizacion.
- El flujo actualiza `PVTA/PVTAT` del renglón y mantiene sincronizacion local-remota de la cotizacion.
- Cotizaciones precio manual vs promoción (2026-05-23): en la tabla de detalle se muestran leyendas neutras de sincronización (`Sincronizando ticket...` / `Sincronizando...`) para no inducir que cada guardado ejecuta reaplicación de promociones.
- Cotizaciones ORD vs precio manual (2026-05-23): al crear/eliminar `ORD` desde el detalle, el `PVTA` manual del renglón se conserva y no vuelve automáticamente a precio de catálogo.
- Detalle cotización UX (actualizado 2026-12-23): «Digite o Escanea» busca UPC completo de 10, 11 o 18 caracteres por sucursal. Para 13 dígitos el backend descarta automáticamente el último y busca por prefijo de 12; no muestra selector ni valida el dígito verificador. La captura de 12 conserva búsqueda heredada por prefijo. API rechaza coincidencias múltiples; renglón usa `CTD=1` y `PVTA` del artículo. Sincronización fallida se informa al usuario. `DAT_ART.UPC` fue ampliada a 18 en DEV; carga masiva permanece limitada a 15.
- Detalle cotización UX (2026-03-10): en la grilla DAT_ART el botón `Agregar` se movió al inicio del renglón.
- Detalle cotización UX (2026-03-10): la columna `DES` en consulta DAT_ART y en detalle de ticket usa texto seleccionable con tooltip para visualizar/copiar la descripción completa.
- Detalle cotización DAT_ART (2026-03-12; contexto CRUD actualizado Ola261): `detalle_cot` consulta artículos con `GET /datart/consulta/PV_CAJAS?suc=<SUC>&sucExact=true&bloqNe=-1`; backend aplica `SUC=@SUC` y visibilidad `BLOQ IS NULL OR BLOQ<>-1` (compatibilidad con registros legacy `BLOQ=NULL`).
- Compatibilidad frontend (2026-03-12): si la respuesta con `bloqNe=-1` llega vacía (backend sin ajuste para `BLOQ=NULL`), la app reintenta sin `bloqNe` y aplica filtro local `BLOQ != -1`.

## Flujo de cierre de cotizacion (PV)
- Pantalla: `PagoCotizacionPage` en `lib/features/modulos/punto_venta/cotizaciones/pago/pago_cotizacion_page.dart`.
- Ruta: `/punto-venta/cotizaciones/:idfol/pago`.
- Ruta secundaria de referencia: `/punto-venta/cotizaciones/:idfol/ref-detalle`.
- Entrada: desde `DetalleCotPage`, con modal previo para elegir tipo de cierre `CA` o `VF`.
- Providers/API del flujo:
- `cotizaciones/pago/pago_cotizacion_providers.dart`
- `cotizaciones/pago/pago_cotizacion_api.dart`
- `cotizaciones/pago/pago_cotizacion_models.dart`
- `cotizaciones/pago/ref_detalle/ref_detalle_providers.dart`
- `cotizaciones/pago/ref_detalle/ref_detalle_api.dart`
- `cotizaciones/pago/ref_detalle/ref_detalle_models.dart`
- La pantalla de pago no renderiza la tarjeta "Contexto del folio"; el contexto se usa internamente para preview/cierre.
- Endpoints backend usados:
- `GET /pv/cotizaciones/:idfol/cierre/context`
- `POST /pv/cotizaciones/:idfol/cierre/preview`
- `GET /pv/cotizaciones/:idfol/cierre/print-preview`
- `POST /pv/cotizaciones/:idfol/cierre`
- `GET /dat-form/consulta/PV_CAJAS` (dropdowns PS/cotizaciones; por defecto solo activas y requiere R efectivo de `PV_CAJAS`)
- `GET /dat-form/consulta/PV_CAJAS` (dropdowns PS/cotizaciones; lectura contextual con R)
- `GET /dat-form` y `GET /dat-form/:idform` (lecturas legacy conservadas)
- `/dat-form/admin*` (mantenimiento maestro; Admin o ACCESO_TOTAL más R/C/U/D por operación de `ADMIN_DAT_FORM/dat-form`; escrituras legacy exigen lo mismo)
- `GET /pv/refdetalle?idfol=:idfol&tipo=:tipo`
- `POST /pv/refdetalle/crear`
- `POST /pv/refdetalle/asignar`
- `DELETE /pv/refdetalle/:idref`
- Dependencia backend:
- `POST /pv/cotizaciones/:idfol/cierre` se ejecuta en API mediante `dbo.sp_pv_cotizacion_cerrar`.
- en cierre exitoso, backend sincroniza `PV_CTR_ORDS.RQFAC` con `REQF/RQFAC` del folio final cuando mueve la ORD a `ESTATUS=2`.
- backend resuelve el folio de pago por `IDFOL` actual o `IDFOLINICIAL`, para que la UI siga operando cuando el cierre cambia el folio visible de `CP` a `CA/VF`.
- Si el SP no existe en SQL Server, la API devuelve `409` y se debe ejecutar `ioe-api/sql/sp_pv_cotizacion_cerrar_create.sql`.
- Si el SP rechaza el cierre por validacion de negocio, la API devuelve `400/409` con mensaje legible (ya no `500` por abortos de transaccion).
- Reglas UI de formas de pago:
- Los dropdowns de PS/cotizaciones usan `GET /dat-form/consulta/PV_CAJAS` (tabla `DAT_FORM`) y respetan `ESTADO` para visibilidad.
- En cierre `CA`, el selector del modal lista `EFECTIVO` y `CREDITO`.
- `CREDITO` y `DEUDOR` no se pueden combinar con otras formas de pago en el mismo cierre.
- `Autorizacion / referencia` y el boton `Generar/Asignar referencia` solo aplican para `TARJETA`, `TARJETA CREDITO`, `CHEQUE`, `TRANSFERENCIA` y `DEPOSITO 3RO`.
- La referencia no se captura manualmente: se crea/asigna en `REF_DETALLE` y se usa `IDREF` como `aut` de la forma.
- El importe acepta formato canónico (`4537.92`) o agrupación válida con coma de miles y punto decimal (`4,537.92`); la app normaliza antes de seleccionar referencia y guardar, rechaza agrupación incorrecta y admite hasta dos decimales.
- Si existen referencias en `CAPTURADO` o `PROCESADO` que no se usan en el payload final, backend rechaza el cierre hasta eliminarlas.
- Mantenimiento maestro de formas:
- ruta listado: `/masterdata/dat-form` (lectura legacy; acciones administrativas usan `/dat-form/admin*`)
- rutas formulario: `/masterdata/dat-form/new` y `/masterdata/dat-form/:id`
- archivos: `lib/features/masterdata/dat_form/dat_form_page.dart`, `dat_form_form_page.dart`, `dat_form_providers.dart`, `dat_form_api.dart`, `dat_form_models.dart`.
- Para `CREDITO`/`DEUDOR`, backend guarda la forma en `PV_CTR_FOL_FORM_SVR` (fallback `PV_CTR_FOL_FORM`) con `IMPP` positivo y `AUT=IDFOL`.
- `TARJETA CREDITO` entra por `DAT_FORM` con `ASPEL=4`; en VF con factura se trata como forma no efectivo y se sincroniza como `FormaPagoSAT='04'`.
- Para `CREDITO`, backend valida disponible usando saldo neto de `DAT_CTRL_CTAS` (`SUM(IMPT)`) con `CTA='101001002'` y `CLIENT=@IDC`; disponible = `FACT_CLIENT_SHP.L_CRED - MAX(-SUM(IMPT), 0)` (cargos negativos consumen crédito y abonos positivos lo liberan).
- Para `CREDITO`/`DEUDOR`, backend inserta cargo en `DAT_CTRL_CTAS` con `CMOV=602`, `CTA='101001002'`, `CLIENT`, `IDFOL`, `NDOC` e `IMPT` negativo.
- Compatibilidad de esquema backend: si `DAT_CTRL_CTAS` no tiene `CMOV`, usa `CLSD`; y cuando existen `FCND`/`RTXT` tambien se llenan en el cargo.
- `NDOC` se genera de forma concurrente en transaccion (sin conteos no seguros), base `N6000001+`.
- compatibilidad backend: el SP de cierre valida `NDOC` con `COL_LENGTH` y SQL dinamico para evitar errores de columna en esquemas legacy.
- Correccion tecnica web: el id temporal de formas se genera con `nextInt(0x100000000)` para evitar `RangeError` al usar `nextInt(1 << 32)` en Flutter Web.
- Con una o mas formas agregadas, la UI bloquea el cambio de `Tipo de cierre` (`CA`/`VF`) hasta que se eliminen todas las formas.
- Ajuste UI adicional: `RQFAC` fue movido al AppBar (junto al selector de tipo de cierre).
- Ajuste UI adicional: el resumen de `Total Caculado por Cotizacion` y `Totales de formas de pago` se presenta en un solo card.
- Ajuste UI adicional: tamanos de labels/importes de resumen se parametrizan en `pago_cotizacion_page.dart` con:
- `_kResumenTituloSize`, `_kResumenLabelSize`, `_kResumenImporteSize`, `_kFormasItemSize`, `_kFormasRefSize`.
- Ajuste UI adicional: se oculto en pantalla el label/valor `IVA integrado sucursal` del resumen.
- Ajuste funcional: cada entrada/reentrada a la pagina de pago vuelve a ejecutar inicializacion y preview para recalcular importes segun `tipotran`, `rqfac` y parametros de IVA backend.
- Ajuste funcional: si el folio ya esta `PAGADO/MB51PROCES`, la pagina de pago rehidrata formas persistidas con `GET /pv/cotizaciones/:idfol/cierre/print-preview` para mostrar `Pagos/Faltante/Cambio` correctos.
- Cotizaciones (2026-07-22): la respuesta de impresión conserva `IMPP` como efectivo recibido y expone `IMPD` como importe aplicado por forma (`IMPP-IMPC`); voucher usa `IMPD`.
- Persistencia funcional: el switch `RQFAC` guarda inmediatamente en `PV_CTR_FOL_ASVR.REQF` (via `PATCH /pvctrfolasvr/:idfol`) para conservar seleccion al salir/entrar.
- Foliado visible: tras `POST /pv/cotizaciones/:idfol/cierre`, la pantalla adopta el `IDFOL` actual devuelto por backend (`SUC-YYYYMMDD-CA|VF-####`) para AppBar, impresión y salida a `MB51PROCES`; la ruta sigue siendo compatible por `IDFOLINICIAL`.
- Apertura de pago desde detalle: el query `rqfac` se arma desde `GET /pv/cotizaciones/:idfol/cierre/context` para evitar valores stale del folio cargado previamente.
- Validacion UI previa: al finalizar, la app revisa `GET /pv/refdetalle?idfol=:idfol` y bloquea cierre si detecta referencias `CAPTURADO/PROCESADO` no utilizadas.
- Si detecta referencias sin uso en esa validacion previa, la app navega directo a `/punto-venta/cotizaciones/:idfol/ref-detalle` con la referencia encontrada seleccionada para gestionar su uso/eliminacion.
- Validacion UI de importe por forma: al agregar/editar, el `impp` de formas no `EFECTIVO` no puede exceder el faltante de la cotizacion (`total - sum(formas restantes)`); solo `EFECTIVO` (única forma o segunda forma) puede exceder para calcular cambio.
- Ajuste tecnico: controles `Radio` migrados a `RadioGroup` en dialogos de seleccion (cliente y referencias) para compatibilidad con Flutter >= 3.32.
- Regla funcional CA: cuando `tipotran=CA`, app fuerza `rqfac=false` y persiste `REQF=0` en `PV_CTR_FOL_ASVR` antes del preview para recalcular importes sin factura.
- Cotizaciones con ORD relacionada (2026-06-26): los totales de detalle, pago, cierre e impresion suman todos los renglones capturados en `PV_TICKET_LOG`; los contramovimientos tecnicos (`CTD < 0` con `TICKET_REL`) se incluyen para cancelar importes y permitir ticket en cero cuando corresponda.
- Al cierre exitoso, backend deja la cotizacion en `PV_CTR_FOL_ASVR.ESTA='PAGADO'` y app no redirige de inmediato.
- Al cierre exitoso, backend ejecuta `dbo.sp_mb51_transmitir_folio` para insertar renglones en `DAT_MB51` y ajustar `DAT_ART.STOCK` por resumen de `ART+SUC`; `ESTA` permanece en `PAGADO`.
- política de fecha de finalización cotización (2026-03): backend registra fecha de proceso actual al cerrar en `PV_CTR_FOL_FORM(_SVR).FCN`, `PV_CTR_FOL_ASVR.FCNM` y movimientos contables de `CREDITO/DEUDOR`.
- En estado `PAGADO`, el boton regresar en pago cambia a icono de candado y, al presionarlo, actualiza `ESTA='MB51PROCES'` para regresar al panel.
- Si una cotizacion en panel tiene `ESTA='PAGADO'`, la seleccion abre directo la pantalla de pago en lugar del detalle.
- El panel de cotizaciones muestra registros con estado `PENDIENTE`, `EDITANDO` y `PAGADO` usando filtro por `ESTA` (sin condicionar por `AUT`); `MB51PROCES` se conserva para salida operativa y ya no aparece en el panel.
- Optimizacion panel (2026-03): la lista de cotizaciones consulta `GET /pvctrfolasvr` con filtros `suc`, `opv` y `search` en backend; la pantalla espera cargar contexto JWT antes de disparar la consulta para evitar carga masiva sin criterios.
- Compatibilidad de consulta (2026-03): la app ya no envia query param `_` en `GET /pvctrfolasvr` para evitar rechazo `400` cuando backend aplica validacion estricta de query.
- Panel cotizaciones UI (2026-03): la tabla usa columnas de ancho dinamico segun contenido y scroll horizontal para mejorar visualizacion de datos largos.
- Panel cotizaciones UI (2026-03): se agregan columnas `CLIEN` y `Razon social receptor`.
- Panel cotizaciones busqueda (2026-03): el input de busqueda permite localizar por `IDFOL`, `CLIEN` y `RazonSocialReceptor`.
- Panel cotizaciones busqueda OPV (2026-03-10): si `Buscar` recibe un valor con formato OPV (4 dígitos), la búsqueda cruzada permite traer folios de otros OPV solo cuando cumplen `AUT='CP'` y `ESTA='PENDIENTE'`.
- Panel cotizaciones seguridad (2026-03): la lista normal conserva filtro estricto por `SUC/OPV`; en búsqueda cruzada (folio/cliente/razón social/OPV) solo se permiten folios de otros OPV con `AUT='CP'` y `ESTA='PENDIENTE'`.
- Paneles PV (2026-03-10): en cotizaciones/devoluciones/pago de servicios, la papelera no elimina físicamente; ahora cambia `ESTA='ANULADO'` por `PATCH /pvctrfolasvr/:idfol` y solo se habilita cuando `ESTA='PENDIENTE'`.
- Paneles PV (2026-03-21): los listados de cotizaciones/devoluciones/pago de servicios excluyen `ESTA='ANULADO'`; se muestran únicamente `PENDIENTE`, `EDITANDO` y `PAGADO`.
- Paneles PV (2026-03-30): los filtros de cotizaciones, devoluciones y pago de servicios permiten que un administrador elija la sucursal y un OPV/Supervisor desde el catálogo de `users`; el backend aplica esos `suc`/`opv` (o el valor del JWT para usuarios no admin) y considera como dueño del folio a cualquier registro cuya `OPV` u `OPVM` coincida con el consumidor actual mientras la `SUC` es la misma.
- Al cierre exitoso, app habilita un boton `Imprimir ticket` debajo de `Finalizar cierre`.
- Al presionar `Imprimir ticket`, app muestra dialogo de ancho 58mm/80mm y abre la vista previa PDF.
- En ticket de cotización (2026-03), si hay formas no `EFECTIVO`, la impresión agrega al final un voucher `SOPORTE RECEPCION PAGO` por cada forma no efectivo.
- En ticket de cotización (2026-03), el voucher agrega espacio en blanco para firma y renglón `Firma cliente` después de `FCN`.
- En impresión de cotización (2026-03), los vouchers se generan en un segundo PDF; al cerrar la vista previa del ticket principal, la app pide confirmación y luego abre la vista previa del PDF de vouchers con el mismo ancho seleccionado (58/80).
- En ticket de cotización (2026-03), se agrega línea de recorte entre `RESUMEN DE ORDS` y `ORDS`; `GRACIAS POR SU CONFIANZA` se imprime después de `RESUMEN DE ORDS` y antes del recorte hacia `ORDS`.
- En ticket de cotización (2026-03-04), se retira del PDF el bloque detallado `ORDS` (barcode `CODE39` + tabla `JOB/ESF/CIL/EJE`); se conserva `RESUMEN DE ORDS` y vouchers. El diseño retirado queda respaldado en `lib/features/modulos/taller/etiqueta/ticket_ords_legacy_layout.dart`.
- Navegacion de regreso en pago: si no esta finalizada la cotizacion vuelve a detalle; si ya esta finalizada vuelve al panel de cotizaciones.
- PDF de cierre (58/80mm): cabecera sucursal (`DAT_SUC`), detalle de articulos (`PV_TICKET_LOG`), totales+formas+cambio, pie transaccional (`OPV/OPVM`, `IDFOL`, `FCNM`, cliente) y ORDs con `ORD + UPC`, codigo de barras `CODE39` y tabla con bordes del detalle.
- Ajuste visual ticket: se removio el encabezado repetitivo `COTIZACION FINALIZADA` y el `IDFOL` mostrado al inicio.
- Ajuste de maquetacion ticket: se aplica margen izquierdo fijo de `2mm` para ambos formatos (58mm y 80mm).
- Regla ticket para cotizacion abierta (`CA`): en la seccion `TOTALES` solo se muestra `Total base` y se oculta el bloque `FORMAS` (se mantienen TRANSACCION y ORDs).
- Ajuste ORDs en ticket: se removio `EST` y el campo `ART` en cabecera de ORD; por cada ORD se imprime `ORD`, `UPC`, descripcion + `TIPO`, codigo de barras `CODE39` y tabla con bordes (`JOB/ESF/CIL/EJE`) usando `PV_CTR_ORDS_DET`.
- Tabla de detalle ORD en ticket: se quitaron guiones en celdas vacias para mostrar celdas limpias.
- Ajuste ticket: entre `TRANSACCION` y `ORDS` se imprime bloque `RESUMEN DE ORDS` con `ORD`, descripcion y `UPC` por orden.
- Ajuste ticket: en `DETALLE` se agrega `UPC` por producto y alternancia de fondo gris/blanco por renglon.
- Ajuste ticket: cada bloque `ORD` inicia con una linea de recorte e icono de recorte para separar ordenes.
- Ajuste ticket: la altura del PDF se calcula de forma dinamica segun el contenido para evitar hojas extra con espacios vacios; mantiene multihoja cuando el detalle realmente excede una sola hoja.
- Ajuste ticket: `MultiPage` usa margen izquierdo explicito de `2mm` para asegurar desplazamiento real del contenido en 58/80mm.
- Ajuste ticket: en 80mm se recalibro la altura dinamica con estimacion mas conservadora (lineas/tablas/buffer por ORDs) para evitar hoja extra; 58mm queda sin cambios de logica.
- Tablas involucradas en el cierre (via API):
- `PV_CTR_FOL_ASVR` (estado e importe final: `ESTA='PAGADO'` al finalizar y `ESTA='MB51PROCES'` al regresar al panel, `IMPT`, `AUT='CA'|'VF'`)
- `PV_CTR_FOL_ASVR` conserva `IDFOLINICIAL` y cambia `IDFOL` visible al cerrar (`CP -> CA/VF`), mientras backend/UI mantienen compatibilidad por ambos identificadores.
- `PV_TICKET_LOG` (base de calculo `SUM(CTD * PVTA)`)
- `PV_CTR_FOL_FORM` (formas definitivas y cambio; en este flujo backend guarda `IMPD` por forma aplicada: `IMPP-IMPC`, y deja `IMPA=0`)
- `PV_CTR_FOL_FORM_SVR` / `PV_CTR_FOL_FORM` (formas definitivas segun disponibilidad de tabla)
- `PV_CTR_ORDS` (al cierre backend cambia `ESTATUS=2` para el folio)
- `DAT_SUC` (`IVA_INTEGRADO` para regla de total)
- El frontend solo presenta y captura formas; el calculo final y validaciones de negocio son autoritativos en backend.
- Para ORDs creadas desde cotizacion, `PV_CTR_ORDS.CLIEN` se maneja como `FLOAT` para soportar IDs grandes; requiere script `ioe-api/sql/PV_CTR_ORDS_CLIEN_float.sql`.

## Flujo de devoluciones PV
- Rutas UI:
- `/punto-venta/devoluciones`
- `/punto-venta/devoluciones/:idfolDev` (selección de artículos)
- `/punto-venta/devoluciones/:idfolDev/detalle` (detalle devolución)
- `/punto-venta/devoluciones/:idfolDev/pago`
- Archivos frontend:
- `lib/features/modulos/punto_venta/devoluciones/devoluciones_page.dart`
- `lib/features/modulos/punto_venta/devoluciones/devoluciones_api.dart`
- `lib/features/modulos/punto_venta/devoluciones/devoluciones_models.dart`
- `lib/features/modulos/punto_venta/devoluciones/devoluciones_providers.dart`
- `lib/features/modulos/punto_venta/devoluciones/detalle/detalle_devolucion_page.dart`
- `lib/features/modulos/punto_venta/devoluciones/detalle/detalle_devolucion_resumen_page.dart`
- `lib/features/modulos/punto_venta/devoluciones/pago/pago_devolucion_page.dart`
- Endpoints usados:
- `GET /pv/devoluciones`
- `POST /pv/devoluciones/crear`
- `GET /pv/devoluciones/:idfolDev/detalle`
- `POST /pv/devoluciones/:idfolDev/devolver-todo`
- `PATCH /pv/devoluciones/:idfolDev/lineas/:lineId`
- `POST /pv/devoluciones/:idfolDev/detalle/preparar`
- `POST /pv/devoluciones/:idfolDev/pago/preview`
- `POST /pv/devoluciones/:idfolDev/pago/finalizar`
- `GET /pv/devoluciones/:idfolDev/print-preview`
- Reglas UI:
- alta por modal envía `IDFOL` origen y `authPassword` de forma separada; rol del operador logueado no determina autorización de supervisor. API valida contraseña contra cuenta activa `SUPERPV`.
- selección de artículos editable solo en `CTDD`; no hay UI para agregar/eliminar artículos ni editar precio.
- `Devolver TODO` asigna `CTDD=DIFD` para líneas permitidas y respeta bloqueos ORD.
- en selección se oculta la columna `DIFD` y el botón principal cambia a `Ir Detalle devolución`.
- detalle devolución ejecuta `POST /pv/devoluciones/:idfolDev/detalle/preparar` para insertar en `PV_TICKET_LOG` únicamente artículos con `CTDD>0`.
- navegación a pago habilitada desde detalle devolución.
- al fallar la carga/preparación del detalle, mostrar el mensaje legible de API con `apiErrorMessage` para que validaciones de negocio no queden ocultas tras `DioException`.
- trazabilidad UI (2026-03): en `/punto-venta/devoluciones/:idfolDev/detalle`, `Ir a pago` se movió al `AppBar` con icono de caja (`Icons.point_of_sale`) y se retiró del bloque de acciones del body.
- trazabilidad UI (2026-03): en la tarjeta de contexto de detalle devolución se ocultaron `AUT dev`, `AUT origen` y `Estado`.
- pago usa preview backend para totales/IVA con `RQFAC` del folio origen (switch visible solo lectura).
- trazabilidad UI (2026-03): en `/punto-venta/devoluciones/:idfolDev/pago`, la tarjeta de contexto oculta `AUT dev`, `AUT origen`, `Tipo` y `Líneas seleccionadas`.
- en pago no se permite agregar, editar ni eliminar formas de pago.
- en pago devolución (2026-03-10): las formas se recargan siempre desde `preview.formasSugeridas` (folio origen) para devolver por el mismo concepto en no efectivo y conservar `aut/ref` para el cierre backend.
- forma devolución = forma origen (2026-03-20): backend valida que devoluciones no `CREDITO/DEUDOR` se finalicen en la misma forma del ticket origen (`EFECTIVO`, `TRANSFERENCIA`, `TARJETA`, `CHEQUE`, `DEPOSITO 3RO`); la UI mantiene formas en solo lectura.
- devoluciones regla simplificada (2026-05-22): en pago devolución, parcial solo cuando origen es `EFECTIVO` único; si origen es mixto o no-efectivo, devolución debe ser total respetando cada forma/referencia origen. Frontend conserva sección de formas no editable.
- forma original (2026-07-06): `TARJETA CREDITO` se acepta en la sección no editable de pago devolución desde `formasSugeridas` y se envía sin transformación para que backend guarde la devolución en la misma forma/ref origen.
- al finalizar devolución, el folio queda en `ESTA='PAGADO'`.
- al finalizar devolución, backend ejecuta `dbo.sp_mb51_transmitir_folio` para insertar renglones en `DAT_MB51` y ajustar `DAT_ART.STOCK` por resumen de `ART+SUC`; `ESTA` permanece en `PAGADO`.
- facturación devolución VF (2026-03-20): al finalizar `POST /pv/devoluciones/:idfolDev/pago/finalizar`, backend sincroniza facturación del folio origen con `sp_fact_sync_folio_vf` y actualiza `FAC_SVR_SHAP/FACT_TICKET_SHP` según `CTD-CTDDF` (devolución total: `ESTATUS='VTA DEV'`, `IMPT=0`; parcial: disminuye `IMPT`).
- saneamiento DVF facturación (2026-03-20): al cerrar devolución, backend depura cualquier registro residual del folio devolución en `FAC_SVR_SHAP/FACT_TICKET_SHP` para evitar filas no deseadas en facturación.
- respuesta de finalización devolución (2026-03-20): el payload incluye `facturacionSync` y la UI de pago muestra confirmación explícita en snackbar sobre el resultado de sincronización en facturación.
- política de fecha de finalización devolución (2026-03): backend reutiliza una fecha de proceso actual única al cerrar para `FACT_IDFOLDEV` (`FCN/FCNR`), `PV_CTR_FOL_FORM(_SVR).FCN`, `PV_CTR_FOL_ASVR.FCNM`, `PV_TICKET_LOG.UPDATED_AT` y movimientos contables relacionados.
- cuando el folio está en `PAGADO`, el botón regresar cambia a candado; al presionarlo actualiza `ESTA='MB51PROCES'` y vuelve al panel.
- al volver al panel desde pago/candado, frontend invalida el provider del panel y recarga la consulta.
- el panel de devoluciones muestra únicamente estados `PENDIENTE`, `EDITANDO` y `PAGADO`; `MB51PROCES` sigue existiendo para salida operativa, pero queda fuera del panel.
- desde panel, si el folio está en `PAGADO`, la selección abre directo la ruta de pago (sin mostrar selección/detalle).
- desde panel, si el folio no está en `PAGADO` pero ya tiene artículos seleccionados (`linesSelected > 0` o alguna línea con `CTDD > 0`), la selección abre directo `/punto-venta/devoluciones/:idfolDev/detalle`; sin selección previa, abre `/punto-venta/devoluciones/:idfolDev`.
- al finalizar se habilita `Imprimir ticket`; al presionarlo abre selector 58mm/80mm y la vista previa PDF con `GET /pv/devoluciones/:idfolDev/print-preview`.
- En ticket de devolución (2026-03), si hay formas no `EFECTIVO`, la impresión agrega al final un voucher `SOPORTE RECEPCION PAGO` por cada forma no efectivo.
- En ticket de devolución (2026-03), el voucher agrega espacio en blanco para firma y renglón `Firma cliente` después de `FCN`.
- En impresión de devolución (2026-03), el voucher se genera en un segundo PDF; al cerrar la vista previa del ticket principal, la app solicita confirmación y luego abre la vista previa del voucher.
- En ticket de devolución (2026-03), se agrega línea de recorte entre `RESUMEN DE ORDS` y `ORDS`; `GRACIAS POR SU CONFIANZA` se imprime después de `RESUMEN DE ORDS` y antes del recorte hacia `ORDS`.
- En ticket de devolución (2026-03-04), se retira del PDF el bloque detallado `ORDS` (barcode `CODE39` + tabla `JOB/ESF/CIL/EJE`); se conserva `RESUMEN DE ORDS` y vouchers. El diseño retirado queda respaldado en `lib/features/modulos/taller/etiqueta/ticket_ords_legacy_layout.dart`.
- En ticket de devolución (2026-03), se homologó el formato con cotizaciones usando bloques `DETALLE`, `TOTALES`, `FORMAS`, `TRANSACCION`, `RESUMEN DE ORDS`, `ORDS` (barcode `CODE39` + tabla `JOB/ESF/CIL/EJE`) y vouchers para formas no `EFECTIVO`.

## Gestion promociones UI (2026-05-10)
- Formulario principal simplificado: descripcion, vigencia, prioridad y estados.
- Boton unico Configuracion reemplaza Criterios + Beneficios.
- Modal unificado con T_BENEFICIO, PRC_DESC/IMP_DESC, sucursales (todas o seleccion multiple), cliente por sucursal unica, DEPA multiple y seleccion opcional de ART/UPC excluyentes.
- Integrado con endpoints /promociones/catalogos/* y /promociones/:idProm/configuracion.
- Filtros del listado: estado, sucursal (DAT_SUC), tipo de promocion (T_PROM) y texto libre.
- Compatibilidad JWT histórica (2026-05-26): al guardar configuración (`PUT /promociones/:idProm/configuracion`), backend tolera claims legacy (`idusuario/userid`) y puede resolver `IDUSUARIO` por `username`. Estado Ola99: CRUD no se concede por rol o nombre; acceso total y sucursal se resuelven con asignaciones Front/`USR_MOD_SUC` en la API. El frontend no cambia payload.
- UX y validaciones (2026-05-26): formularios de promociones muestran mensajes de campos obligatorios y validaciones contextuales por tipo de beneficio, corrigiendo envíos con campos nulos sin retroalimentación.
- Cliente en configuración (2026-05-26): se reemplaza dropdown por modal con buscador y selección única; se muestran clientes de la sucursal seleccionada y se evita crash por duplicados en valores de dropdown.
- Catálogo clientes (2026-05-26): backend entrega clientes por sucursal desde `FACT_CLIENT_SHP` usando filtro `ESTATUS=0` y `IDC` como `CLIENTE`; frontend consume lista completa y deduplica por `CLIENTE`.

## Contrato horario CDMX (2026-11-04)

Fechas comerciales usan adaptación compartida SQL/API/Flutter, sin falsa Z ni conversión por zona del dispositivo; auditoría conserva UTC. MB51 adapta FCND/FCNC y filtros de calendario; PS/conteos comparten contrato central de respuesta. Mantener separado alcance de reparación FCNC de 15 filas NC300007708 y despliegue preventivo pendiente. [Contrato y validación](../../../../ioe-api/docs/CONTRATO_FECHAS_CDMX.md).
