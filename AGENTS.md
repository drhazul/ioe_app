# Instrucciones de agente para ioe_app

Catálogo DAT_ART: modificación masiva de UPC con vista previa y conflictos, requiere API y SQL contrato 2. Detalles en `docs/modules/inventarios/README.md`; SQL y API local activos en desarrollo; UAT pendiente.

## Editor de jerarquías JRQ
- Pantalla en `lib/features/modulos/catalogo/jerarquias`, ruta `/catalogo/jerarquias`, con entrada desde DAT_ART.
- Comprobar R del par `DAT_JAA_CAT`/`jrq` antes de cargar maestros; backend valida también cada operación.
- Mantener seis paneles, búsqueda, filtro de padre, paginación, libro de seis hojas, plantilla, preview y aplicación por hoja. No agregar edición individual ni borrado sin decisión explícita.
- Aplicar altas con C y cambios con U; si una hoja mezcla ambas acciones, exigir ambas. JRQ es global y no usa `USR_MOD_SUC`.

> C01 retirado de master productivo el 2026-11-05; desarrollo preservado en feature/lealtad-c01-preservado-20261105. Fechas comerciales se presentan sin convertir zona del dispositivo.

- C01 cotizaciones (2026-10-23): **Consultar lealtad** y **Volver a consultar** repiten solo GET del folio existente; un fallo conserva participación sin confirmar y muestra código seguro. FCN ISO UTC debe pasar por `formatCotizacionDate` para mostrar día local, sin alterar dato persistido. Contrato en `ioe-api/docs/modules/punto_venta/LEALTAD_C01_DIAGNOSTICO_20261023.md`.

- Punto de venta / Fecha de proceso (2026-10-15): la UI consume fechas de folio y cierre generadas por API en hora local de México; fechas de negocio editables permanecen como fueron capturadas. Corrección afecta folios CP/CA/VF, devoluciones MB51 y sellos de facturación, sin cambio de contrato Flutter.

- DEV_PROVD / Devoluciones a proveedor (2026-08-28): feature `lib/features/modulos/devoluciones_proveedor`; rutas `/modulos/devoluciones-proveedor` y `/:doc`; acceso desde `MOD_FRONT.DEV_PROVD`. Mantener reglas críticas de reserva, autorización y movimiento 102 exclusivamente en API/SP.
- DEV_PROVD / Filtros (2026-09-03): proveedor usa `ID - nombre` y orden numérico. Estatus visibles: `BORRADOR`, `AUTORIZADA`, `NO ACEPTADA`, `EN TRANSITO`, `RECIBIDA`, `PENDIENTE`, `CANCELADA`; solo `NO ACEPTADA` conserva el valor interno `RECHAZADA`.
- DEV_PROVD / Acciones listado (2026-09-03): el ojo solo abre el documento. Toda transición debe mostrar confirmación antes de llamar la API; Rechazar confirma después de capturar el motivo. Cancelar permanece habilitado mientras la fila no esté procesando. El AppBar muestra Envíos consolidados.
- DEV_PROVD / Nueva devolución (actualizado 2026-09-14): obtener Sucursal de `DAT_SUC`, excluyendo `000`; Proveedor usa `ID - nombre` ordenado numéricamente como el filtro principal; no mostrar captura de O.C. y permitir una recepción opcional (vacía para devolución manual). Observaciones es opcional.
- DEV_PROVD / Detalle (2026-09-03): las acciones de autorización/rechazo viven en el listado. El detalle no editable es solo lectura, sin Autorizar/contabilizar, Rechazar ni columna Acciones; BORRADOR conserva captura, edición y eliminación.
- DEV_PROVD / Alta de artículo (actualizado 2026-09-14): replicar panel de Transferencias con `SUC`, búsqueda por `ART/UPC/DES/Todos` y filtros jerárquicos; cantidad positiva y motivo pertenecen al renglón, mientras la fotografía JPG/PNG/WEBP de 500 bytes a 500 KB es única por documento.
- DEV_PROVD / Selección de recepción (2026-09-14): marcar un artículo de la recepción crea su detalle con la cantidad disponible y motivo predeterminado; desmarcarlo elimina el detalle. El botón Enviar a autorización se habilita con al menos un detalle seleccionado y procesa exclusivamente esa selección.
- DEV_PROVD / Captura de artículo (2026-09-03): el segundo panel es compacto, contiene solo artículo/disponible, cantidad, motivo, lote, caducidad y fotografía; no mostrar Observaciones.
- DEV_PROVD / Listado (2026-09-03): mostrar documentos en tabla paginada siguiendo Órdenes de compra; no mostrar columna Consolidar, etiquetar como Artículos el conteo de renglones y conservar la acción para abrir detalle.
- DEV_PROVD / Impresión (2026-09-05): en la tabla mostrar solo el consecutivo posterior al último guion, sin modificar el `doc` completo usado por API/rutas. La selección admite varias filas y se conserva entre páginas; el icono Imprimir permanece visible, deshabilitado sin selección, y abre `Printing.layoutPdf` con un solo PDF carta horizontal donde cada documento empieza en hoja nueva; no usar descarga directa.
- DEV_PROVD / Folio detalle (2026-09-07): el AppBar del detalle, incluido el acceso inmediato después de crear, muestra `Devolución a Proveedor` seguido del segmento posterior al último guion. Nunca recortar el valor completo usado por providers, rutas o llamadas al API.
- DEV_PROVD / Documento origen (2026-09-08): no mostrar el buscador general de artículos en el detalle. La tabla de origen se obtiene de `/sugeridos/:nped` o `/recepciones/documentos/:docrec`, muestra todos los renglones y abre Capturar artículo con el artículo precargado.
- DEV_PROVD / Importación Excel (2026-09-12): el archivo debe incluir los encabezados `ART`, `DESC` y `CTDA`; cada fila exige artículo y descripción no vacíos, y cantidad numérica mayor a cero.
- DEV_PROVD / Acciones e importes (2026-09-12): en la tabla sin documento origen, Acciones muestra botones directos Editar y Eliminar; no ofrecer alta/cambio de evidencia como acción independiente por artículo. La importación sin costo debe omitir `costo` para que el SP use `DAT_ART.CTOP` y la respuesta refresque importe por renglón y total del encabezado.
- DEV_PROVD / Fecha (2026-09-03): el listado incluye filtro de fecha exacta `YYYY-MM-DD` mediante calendario; consultar envía la misma fecha como `from/to` y limpiar la restablece.

> Abre otros README/AGENTS solo si la tarea lo exige; evita cargar contexto extra.

## Contexto del proyecto
- Inventarios / Recepcion de mercancias (2026-08-11): feature `lib/features/modulos/recepciones` con rutas `/modulos/recepciones` y detalle por `NPED`; Home resuelve `DAT_REC`. La UI consume `/recepciones` y nunca contabiliza inventario directamente.
- DAT_REC / Pedidos pendientes: no precargar resultados; exigir filtro y cargar sucursales autorizadas desde `DAT_SUC` y excluir `000`.
- DAT_REC / Filtros: proveedor debe ser dropdown ordenado; limpiar restablece criterios y resultados.
- DAT_REC / Jerarquías y rechazo (2026-08-18): en el detalle reutilizar los catálogos JRQ de Mermas para `DEP/SDEP/CLS/SCLS/SCLS2`, complementar con `SPH/CYL/ADIC` y permitir cualquier criterio individual sin exigir completar la jerarquía; conservar vista por artículo y vista agrupada por ruta jerárquica. El rechazo total del Encargado exige motivo y queda visible como `RECHAZADO` solo para Jefe/Analista.
- DAT_REC / Formulario final (2026-08-18): mostrar el tipo calculado en modo bloqueado; permitir folios adicionales, cualquier carácter en Guías de envío y capturar Paquetería antes de Observaciones.
- DAT_REC / Revisión Jefe (2026-08-18): solo `IDROL=2` puede editar datos documentales y costo de una recepción `VALIDADO`; mostrar folios en bloques separados. El botón administrativo `Rechazar` devuelve a sucursal, cierra el detalle y la O.C. reaparece `PROCESADO` con borrador rehidratado.
- DAT_REC / Borrador automático: guardar en el borrador existente todos los cambios de captura del Encargado (cantidades, calidad y datos documentales) para rehidratarlos al regresar después de una sesión cerrada por inactividad.
- Órdenes de compra / Filtro por Inventarios (2026-08-20): Jefe (`IDROL=2`) y Analista (`IDROL=9005`) no muestran `PARCIAL` en el selector de estatus; no retirar esa opción del catálogo global ni de otros perfiles.
- Órdenes de compra / Rechazo de recepción (2026-08-21): una recepción `RECHAZADO` sincroniza la O.C. al mismo estatus. El Jefe puede filtrarla, cancelar la O.C. o abrirla para editar exclusivamente cantidades; agregar/eliminar artículos y editar costo/unidad permanecen bloqueados.
- Órdenes de compra / Devolver rechazo (2026-08-21): el Jefe puede devolver una O.C. `RECHAZADO` a la sucursal indicando motivo; la O.C. vuelve a `PROCESADO`, el detalle se cierra y el Encargado recibe un borrador limpio para recapturar cantidades.
- Órdenes de compra / Validadas (2026-08-21): el filtro del Jefe incluye `VALIDADO` y lista O.C. cuya recepción ya fue validada por sucursal y está pendiente de revisión o contabilización administrativa.
- Órdenes de compra / Cancelar validada (2026-08-21): el Jefe puede cancelar una O.C. `VALIDADO`; la acción exige confirmación, deja la recepción técnica en `CANCELADO` y la O.C. visible como `ANULADO`, solo si no existen cantidades recibidas ni movimientos de inventario.
- App Flutter feature-based (`lib/features`) con Riverpod, go_router y Dio.
- Consume `ioe-api` (NestJS + MSSQL) para auth, maestros, inventarios, control de cuentas y punto de venta.
- Entorno: `lib/core/env.dart` y `assets/.env` (solo release).
- Alcance de cambios en este AGENTS: actualizar aquí solo cuando se modifique estructura global, rutas base o se creen/eliminan módulos. Cambios funcionales específicos se documentan en los AGENTS/README del módulo impactado.

- Facturación / Timbrado CFDI con Quadrum (2026-09-14 a 2026-10-10): las pantallas de Quadrum viven en `lib/features/modulos/facturacion/csd/` y `lib/features/modulos/facturacion/Pruebas_api/`. El panel `/facturacion/correo` está preparado con Gmail OAuth; API y DDL están en el repositorio/`IOELOCAL`, falta despliegue activo y UAT. `facturacion_page.dart` (Facturify) no se toca. Reglas de trabajo en la sección «Facturación CFDI con Quadrum».
## Pruebas automatizadas
- `flutter analyze` y `flutter test` antes de entregar.
- Si hay cambios coordinados con `ioe-api`, validar también el backend (`npm test`).

## Arquitectura y estructura real
- `lib/main.dart`: bootstrap, carga opcional de `.env`, health check `/health`, `ProviderScope`.
- `lib/core/`: auth, router, env, cliente Dio, storage y utilidades compartidas.
- `lib/features/masterdata/`: catálogos y seguridad administrativa.
- `lib/features/modulos/`: inventarios, catálogo `datart`, MB51/MB52, control de cuentas, taller y punto de venta.
- Catálogo DAT_ART (2026-04): la ficha permite editar `UPC`; antes de guardar se valida que no esté asignado a otro `ART` de la misma sucursal.
- Punto de venta / Pago de Servicios (2026-04): el cierre operativo al salir de pago usa `ESTA='CERRADO_PS'` (compatibilidad de lectura para históricos en `TRANSMITIR`).
- Punto de venta / Pago de Servicios (2026-05-06): en detalle de adeudos PS, los botones `Ver registros` y `Asignar referencia` se mantienen en una sola línea para evitar superposición visual.
- Punto de venta / Pago de Servicios (2026-05-22): en impresión de voucher PS (pago y reimpresión), `IMPD` se muestra con importe de cada comprobante (`forma.impp`) y no con el total de la operación.
- Punto de venta / Pago de Servicios (2026-07-24): frontend conserva renderizado individual de cada comprobante; la corrección de duplicación de entrega se aplica en `sp_ps_pago_finalize` y Caja General mediante SQL.
- Punto de venta / Cotizaciones cierre mixto (2026-05-14): en pago de cotizaciones, `CREDITO` y `DEUDOR` no se mezclan con otras formas; las formas no `EFECTIVO` no pueden exceder pendiente en su turno de captura y solo `EFECTIVO` puede exceder para cambio.
- Punto de venta / Captura de importe para referencias de cotización (2026-10-08): el modal acepta importe sin agrupación (`4537.92`) o con coma de miles y punto decimal (`4,537.92`); normaliza de forma estricta antes de seleccionar referencia y guardar. Contrato API sigue numérico, sin cambio.
- Punto de venta / Cotizaciones rehidratacion de pago pagado (2026-06-18): al reabrir `/punto-venta/cotizaciones/:idfol/pago` con folio `PAGADO/MB51PROCES`, la UI rehidrata formas persistidas desde `GET /pv/cotizaciones/:idfol/cierre/print-preview` para mostrar `Pagos/Faltante/Cambio` correctos.
- Punto de venta / Devoluciones regla simplificada (2026-05-22): en pago de devolución, parcial solo cuando origen es `EFECTIVO` único; si origen es mixto o no-efectivo, debe ser devolución total respetando cada forma de pago origen; UI conserva bloque no editable.
- Punto de venta / Devoluciones forma original (2026-07-06): la UI sigue tomando `formasSugeridas` del backend; `TARJETA CREDITO` debe mostrarse y enviarse sin edición como forma válida de devolución con referencia origen.
- Facturación / Cliente fiscal (2026-04-06): en edición de datos fiscales (módulo `FACTURA_MTTOCLIENTE` y diálogo de validación) la `SUC` del cliente es inmutable; no se envía `SUC` desde frontend al actualizar.
- Ordenes de trabajo / Asignar (2026-04-21): la selección de colaborador toma `DAT_LAB.SUC` del laboratorio asignado a cada ORD; si se mezclan ORDs de laboratorios en sucursales distintas, el flujo se bloquea hasta separarlas.
- Ordenes de trabajo / Consulta estado (2026-04-23): el panel conserva criterios por modo (`operativo`/`estado`), la columna `OPV` muestra `USUARIO.NOMBRE`, el nuevo módulo `/taller/ordenes-trabajo/estado` es solo lectura para `admin`/`jefe taller`/`analista`, y el detalle permite capturar `HR_ENT` con máscara `HH:MM`; la etiqueta muestra `FCNS`, cliente en tipografía reforzada y QR con más separación.
- Ordenes de trabajo / Consulta estado (2026-06-18): en detalle de ORDs con estado `11`, el modal agrega `Imprimir evidencia` para generar PDF con cabecera, detalle, folio de entrega y firma de entrega capturada en el folio.
- Ordenes de trabajo / Consulta estado (2026-10-13): los criterios de flujo histórico y matriz de visibilidad se aplican antes de paginar y contar; al seleccionar un flujo la grilla presenta únicamente esa fila histórica por ORD.
- Ordenes de trabajo / Incidencia (2026-04-07): `Regresar incidencia` valida `ESTSEGU=8` con colaborador asignado y cambia a `ESTSEGU=9`; `Regresar a tienda` desde `9` decide `9.1/9.2` por `TIPOM`.
- Ordenes de trabajo / Cambio material y Merma (2026-04-08): el modal de detalle usa `GET/POST /ordenes-trabajo/:iord/cambio-merma/*` para contexto/preparación/retrabajo/autorización final con `selCtrlOrd` (`NULL/0/13/14/15`), `CTD_C_M` (`1|0.5`), resumen enriquecido y cálculo homologado (`subtotal/iva/total/diferencia`).
- Ordenes de trabajo / Cambio material y Merma (2026-04-09): la captura refleja cálculo homologado a cotizaciones abiertas usando tipo/fiscalidad del folio origen (`AUT/ORIGEN_AUT`, `REQF/RQFAC`) junto con `DAT_SUC.IVA_INTEGRADO`.
- Ordenes de trabajo / Cambio material y Merma (2026-04-19): se agrega botón `Crear Nueva ORD` para crear staging (`PV_ORD_CAMBIO_MERMA_TMP`); sin staging no se muestran campos/acciones de captura, y la recaptura sigue permitida cuando `selCtrlOrd=15`.
- Ordenes de trabajo / Cambio material y Merma (actualizado 2026-07-24): la nueva ORD usa `DAT_ART.PVTA`; la original usa snapshot histórico propio (`PVTA` unitario + `PVTAT` total). Siempre se calcula diferencia, incluso con misma ART, aplicando `CTD_C_M` e IVA según `DAT_SUC`/folio.
- Ordenes de trabajo / Cambio material y Merma (2026-04-21): `Solicitar autorización` fija `selCtrlOrd=14`; `Retrabajo` devuelve a `15`; `Autorizar` visible solo para `admin`, `ANALISTA_INV` e `INVJEF` crea la nueva ORD y anula la original.
- Ordenes de trabajo / Cambio material y Merma (2026-04-22): la sección `Nueva ORD` debe mostrar `Diferencia` y el estado `Saldo a favor/en contra` con el valor calculado para el artículo capturado.
- Ordenes de trabajo / Cambio material y Merma (2026-06-17): `Subtotal` e `IVA` de `ORD original` se anclan al `PVTAT base` del ticket log; el PDF deja visible ese origen como `PVTAT base`.
- Ordenes de trabajo / Cambio material y Merma (2026-06-17): `CTD_C_M` depende de `CTD` original (`1` -> `1|0.5`, `0.5` -> `0.5`) y la diferencia económica compara el total original prorrateado contra el total nuevo.
- Ordenes de trabajo / Cambio material y Merma (2026-07-09): en autorización final, si API devuelve error genérico la UI informa que no pudo asentar autorización; backend corrige generación de `DAT_CTR_DOC.DOC` para diferencias contables.
- Ordenes de trabajo / Panel ORDs (2026-04-21): `ANALISTA_INV` e `INVJEF` operan revisión de cambio/merma con flujo `selCtrlOrd=14`; la visibilidad operativa final se controla por matriz de flujos en backend.
- Ordenes de trabajo / Garantía (2026-04-29): el módulo de entregadas se restaura en Home para `admin`/`JEF_TALLER`, muestra solo `Ver detalle`; desde detalle la acción `Garantía` mueve `11 -> 9.3`, permite editar comentario y agrega `Aplicar merma o cambio` solo en `9.3` (captura `TIPOM` 1/2 + `MOTR`) para continuar el mismo flujo de `9.1/9.2`.
- Ordenes de trabajo / Recepción laboratorio externo (2026-05-01): `Recibir en taller` habilita también a `ANALISTA_ORD/ANALISTA` para ORDs de laboratorio externo; la recepción cambia `5 -> 10` en externo y conserva `5 -> 7` en laboratorio interno.
- Ordenes de trabajo / Envío y recepción laboratorio externo (2026-05-03): al `Enviar a taller`, si el laboratorio asignado (`DAT_LAB.UBILAB='EXTERNO'`) la ORD cambia `3 -> 9` (pendiente recibir en analista); `Recibir en taller` para `ANALISTA_ORD/ANALISTA` valida flujo `9` externo y aplica `9 -> 10`, mientras interno conserva `5 -> 7`.
- Ordenes de trabajo / Matriz persistente de visibilidad (2026-05-03): frontend consume la visibilidad de flujos que backend resuelve desde `dbo.DAT_JAO_ORD_FLUJO_VIS` (módulo `DAT_JAO_ORD`), incluyendo excepción de flujo `9` solo para laboratorio externo.
- Datos Maestros / Visualización por ROLL en ORD (2026-05-03): acceso en `/masterdata/ord-flujo-vis` con filtros dropdown `ROLL`/`ESTSEGU`; alta/edición con combos `ROLE_CODE` (tabla `ROL`) y `ESTA` (`DAT_EST_ORD`), campo `MODULO` bloqueado y `ORDEN` automático.
- Datos Maestros / Módulos Front unificado (2026-05-04): se elimina acceso directo `/#/masterdata/datmodulos` del menú `/#/masterdata`; el CRUD de módulos se centraliza en `/#/masterdata/access/mod-front` reutilizando pantalla `datmodulos` (sin duplicar CRUD).
- Datos Maestros / Enrolamiento Front por usuario (2026-05-04): se agrega gestión en `/#/masterdata/access/enrolamiento-front-usr`; Home prioriza asignaciones activas de `USR_GRUPMOD_FRONT` por usuario y, si no existen, usa fallback por rol (`ROL_GRUPMOD_FRONT`).
- Datos Maestros / Enrolamiento Front por usuario (2026-05-04): la pantalla agrega dropdowns `Sucursal` y `Departamento` para filtrar el selector de usuario antes de asignar grupos front.
- Datos Maestros / Acceso por sucursal (2026-05-04): `/#/masterdata/access-reg-suc` incorpora dropdowns `Sucursal (usuario)` y `Departamento` en CRUD principal y popup de vinculación para filtrar listado y catálogos (`Módulo Front` / `Usuario`) con el mismo criterio.
- Datos Maestros / Acceso por sucursal (2026-05-06): el filtro `Departamento` en `/#/masterdata/access-reg-suc` usa coincidencia por `departamento de usuario OR departamento del módulo`; el dropdown muestra unión de departamentos (ya no intersección estricta).
- Datos Maestros / Colaboradores compartidos por sucursal (2026-06-18): se agrega CRUD en `/#/masterdata/access/suc-colab-acceso` para parametrizar sucursal destino/origen y administrar `DAT_SUC_COLAB_ACCESO`; la pantalla se usa para compartir catálogo de colaboradores sin hardcode en ORD.
- Datos Maestros / Usuarios y Empresas (2026-06-25): se agrega CRUD `/#/masterdata/empresas`; alta/edición de usuarios reordena Sucursal/Departamento/Rol, filtra Rol por Departamento, oculta Nivel, compone Correo con empresa y sugiere usuario de cajas desde `PV_OPV.IDOPV` `5000-5999`.
- Datos Maestros / Entidades fiscales (2026-10-21): `/#/masterdata/entidades-fiscales` permite a ADMIN ROL 1 revisar/editar personas contribuyentes y vincularlas a sucursales con estado y vigencia; candidatos importados siguen `PENDIENTE`, sin activar contabilización. Control conjunto back/front/SQL en `../ioe-api/docs/CONTROL_CAMBIOS_DESARROLLO_PRODUCCION.md`.
- Ordenes de trabajo / Panel ORDs (2026-05-06): `ANALISTA_INV` e `INVJEF` pueden consultar catálogo de asignados sin bloqueo de rol para filtros del panel.
- Ordenes de trabajo / Panel ORDs (2026-05-06): backend repone criterio de cola para inventarios (`selCtrlOrd=14`) en `sp_ordenes_trabajo_panel`; frontend debe asumir que la lista operativa depende de ese filtro servidor.
- Ordenes de trabajo / Panel ORDs multi-sucursal analista (2026-05-22): para usuarios `ANALISTA_ORD/ANALISTA` con acceso multi-sucursal en `USR_MOD_SUC`, al seleccionar sucursal explícita (ej. `DF14`) el panel debe mostrar ORDs recientes de esa sucursal; backend omite recorte por `HOME_SUC` cuando `@SUC` ya viene definida.
- Ordenes de trabajo / Validación y edición multi-sucursal por IORD (2026-05-29): en panel y páginas directas, validaciones por código y guardado de detalle envían `suc` opcional al backend; corrige caso `UDF04ANALISTATALLER` con acceso `DF04/DF14` que recibía `No existe ORD ... o no tiene acceso` al operar ORDs DF14.
- Ordenes de trabajo / Cambio-merma integridad artículo-descripción (2026-05-29): en captura/autorización final, cuando el artículo nuevo es distinto al original no debe mostrarse ni persistirse descripción heredada; la nueva ORD debe quedar con descripción del artículo seleccionado y sin heredar motivo de merma/cambio.
- Ordenes de trabajo / Contexto sucursal en validaciones por código (2026-05-30): en panel y páginas directas, cuando no hay sucursal explícita confirmada para la operación, frontend ya no debe forzar `suc` del usuario (`USUARIO.SUC`) en payload `*/validar`; backend resolverá sucursal por código/`USR_MOD_SUC`.
- Ordenes de trabajo / ORDs derivadas cambio-merma (2026-05-22): en `Recibir en tienda`, las ORDs derivadas por cambio/merma (con relación `REEORD`) siguen flujo normal `9 -> 10`; el remapeo `9 -> 9.1/9.2` queda solo para incidencias reales (`TIPOM=1|2`), evitando que la nueva ORD vuelva a merma/cambio.
- Datos Maestros / Puestos migrado a ROL (2026-05-05): la app deja de enviar `IDPUESTO` en `/users`, el menú/ruta `/masterdata/puestos` redirige al mantenimiento de `roles`, y catálogos de cargos consumen `ROL` para compatibilidad con bases sin tabla `PUESTO`.
- Entorno dev API (2026-05-14): `Env.apiBaseUrl` en desarrollo web/desktop apunta a `http://127.0.0.1:3000` para usar backend local actualizado y evitar `404` de servidores remotos con build desfasado.
- Merma / Admin full acciones (2026-05-27): en `DAT_JAA_MERM`, usuarios admin (`IDROL 0/1` o `username=ADMIN`) deben ver botones completos de gestión/detalle para pruebas (`Nuevo`, `Revisar`, `Contabilizar`, `Anular`, `Detalle documento`, `Imprimir etiqueta`) y ya no quedan en modo solo impresión por estatus `CONTABILIZADO`.
- Merma / Botón detalle en abiertos-pendientes (2026-05-27): en `Gestión de merma`, cuando documento está `ABIERTO` o `PENDIENTE` debe mostrarse botón `Detalle documento` para entrar a captura completa y permitir agregar/eliminar artículos.
- Merma / Retiro botón consulta (2026-05-27): se elimina botón `Ver en consulta` tanto en panel `/#/modulos/merma/gestion` como en `detalle documento`.
- Punto de venta / Gestión de promociones (2026-05-09): se agrega módulo front en `lib/features/modulos/punto_venta/promociones/*` con ruta `/#/punto-venta/promociones`; `home_page.dart` resuelve código `DAT_JAA_DESC` hacia esa ruta y `punto_venta_home_page.dart` agrega card `Gestión promociones`.
- Inventarios / Merma (2026-05-15): se agrega feature `lib/features/modulos/merma/` (data/domain/providers/presentation) con páginas separadas de gestión, auditoría, consulta y reportes; `router.dart` registra rutas `/modulos/merma/*` y `home_page.dart` mapea `DAT_JAA_MERM`/aliases para navegación operativa.
- Inventarios / Merma (2026-05-18): se permite registrar el mismo artículo en un documento cuando el motivo cambie; la validación de duplicidad en backend solo rechaza renglón activo con combinación exacta (`ART`, `MOT_M`).
- Inventarios / Merma (2026-05-20): la vista de gestión/detalle debe permitir editar área responsable por renglón (`DET_ART_MERMA.AREAM`) y capturar evidencia de imagen por renglón (`EVI_M`) desde cámara, galería o archivo local, mostrándola en la columna `Evidencia`.
- Inventarios / Merma (2026-05-20): `AREAM` opera como texto libre (sin catálogo), debe persistir desde alta/edición de artículo y mostrarse en su columna de detalle.

- Inventarios / Merma (2026-06-12): la evidencia adjunta en `MermaAddItemDialog` se comprime antes de generar el data URL y se bloquea si queda arriba de 500 KB para evitar `request entity too large`.

- Inventarios / Transferencias entre sucursales (2026-06-09): se agrega feature `lib/features/modulos/transferencias` con rutas `/modulos/transferencias` y `/modulos/transferencias/:doc`; Home resuelve `DAT_JAA_TRAN` hacia gestion y el flujo consume `/transferencias`.
- DAT_JAA_TRAN / Captura recuperable: los editores de cantidades guardan los valores válidos automáticamente en el detalle mientras se captura; conservar la confirmación explícita de las transiciones de estado.
- Inventarios / Reportes traspaso entre sucursales (2026-06-17): `DAT_REP_TRAN` navega a `/modulos/transferencias-reportes`, solo para jefe de inventarios, sin notificaciones y con detalle de solo lectura.
- Inventarios / Planeacion y sugeridos de compra (2026-07-10): se agrega feature `lib/features/modulos/sugeridos` con ruta `/modulos/sugeridos`; Home resuelve `DAT_JAA_SUG` y la UI consume `/sugeridos` para calcular sugeridos en una pantalla inicial sin resultados precargados, con sucursales obtenidas de `DAT_SUC` según permisos, sin `000`, filtros de linea/categoria/marca/tipo de producto, crear O.C. y exportar CSV.
- Inventarios / Ordenes de compra (2026-07-16): `DAT_ORD_COMP` debe resolver a `/modulos/ordenes-compra`; este modulo lista O.C. y conserva el boton superior de nueva O.C. El AppBar de `/modulos/sugeridos` no debe mostrar boton de nueva O.C.
- Punto de venta / Gestión de promociones (2026-05-26): backend de configuración (`GET/PUT /promociones/:idProm/configuracion`) agrega compatibilidad JWT legacy (`idusuario/userid` y fallback por `username`) y reconocimiento admin por `roleId/IDROL/idRol` con default `0,1`; frontend mantiene contrato.
- Punto de venta / Gestión de promociones (2026-05-26): formularios de promociones ahora muestran validación visual de campos obligatorios (crear/editar promo, agregar tipo y configuración), eliminan pantallazo rojo por valores duplicados en dropdown y cambian selección de cliente a popup con buscador + selección única.
- Punto de venta / Gestión de promociones (2026-05-26): la carga de clientes en configuración toma catálogo backend filtrado por `FACT_CLIENT_SHP.SUC` y `FACT_CLIENT_SHP.ESTATUS=0` usando `IDC` como `CLIENTE`; el popup de cliente muestra listado completo deduplicado por `CLIENTE`.
- Punto de venta / Cotizaciones precio manual vs promoción (2026-05-23): en detalle de cotización el estado visual de sincronización se vuelve neutro (`Sincronizando...`) para no sugerir reaplicación de promoción durante cambio manual de `PVTA`.
- Punto de venta / Cotizaciones ORD vs precio manual (2026-05-23): al crear/quitar ORD desde detalle de cotización, el renglón debe conservar `PVTA` manual; backend ya no recalcula promoción en esa operación.

## Facturación CFDI con Quadrum

Pantallas del camino de Quadrum. **Separadas de las de Facturify**, que no se modifican.

### Regla que no se rompe
- `lib/features/modulos/facturacion/facturacion_page.dart` es la pantalla de Facturify: **no se toca**. La copia con acciones de Quadrum es `Pruebas_api/facturacion_quadrum_page.dart`, y es la única que se modifica.
- La copia tiene sus propios proveedores (`Pruebas_api/facturacion_quadrum_providers.dart`). Al invalidar el listado desde un diálogo, usar ese y no el de la pantalla original.
- En `lib/core/router.dart`, el guard autoriza CSD por `FACTURA_CSD`/`FACTURA_CERTIFICADOS`, Quadrum por `FACTURA_QUADRUM` (compatibilidad `FACTURA_PRUEBAS`) y Correo a administración más `IDROL=8002` (`facturacion - FACTURACION DE TIENDAS`); conservar acceso de códigos generales de facturación.

### Dónde está cada cosa
- `csd/`: alta y listado de certificados y cuentas del PAC (`/facturacion/csd`).
- `Pruebas_api/facturacion_quadrum_page.dart`: la tabla, con la columna de acciones.
- `Pruebas_api/quadrum_folio_acciones.dart`: el diálogo de ⋮.
- `Pruebas_api/nota_credito_dialog.dart` y `complemento_pago_dialog.dart`: los dos flujos que cuelgan de una factura.
- `Pruebas_api/cfdi_quadrum_api.dart`: cliente de `/cfdi/*`, incluidas las descargas en bytes.
- `Pruebas_api/cfdi_correo_page.dart`: panel `/facturacion/correo`; JWT + guard de API limitan configuración y reintentos a administración y `IDROL=8002` (`facturacion - FACTURACION DE TIENDAS`).
- OAuth se abre desde gesto de usuario. El refresh token se persiste cifrado en backend; nunca agregar secretos o tokens a Flutter.

### Al habilitar o deshabilitar botones
- Los candados se deciden con datos del renglón: `CFDI_UUID` para saber si está timbrado, `CFDI_STATUS` y `CFDI_CANCEL_STATUS` para saber si está cancelado o en trámite.
- `_pickText` devuelve `'-'` cuando el dato falta, **no cadena vacía**. Comparar solo con `isNotEmpty` da falsos positivos y enciende botones que no deberían estarlo.
- Un botón apagado debe decir por qué, en el tooltip o debajo. El usuario no tiene por qué adivinar si falta el CSD, si ya está timbrado o si está cancelado.
- La pantalla no es el único guardián: toda regla que importe va también en la API, porque la pantalla puede estar desactualizada y los endpoints se pueden llamar por fuera.

### Al ejecutar acciones
- Lo que escribe en la base —timbrar, cancelar, consultar estatus— debe refrescar el listado al terminar (`cambiaElFolio: true` en `_correr`), o el renglón se queda con el estado viejo hasta cambiar de filtro.
- Lo que solo lee —simular, consultar— no refresca, para no recargar 150 renglones de a gratis.
- Timbrar, cancelar, emitir una nota o un complemento piden confirmación: gastan timbre y no se deshacen.

### Descargas
Reusan `package:ioe_app/core/download_helper.dart`, que resuelve web y deja un stub en lo demás. Las respuestas vienen en bytes, así que el cuerpo de un error también: `cfdi_quadrum_api.dart` lo decodifica para poder mostrar el mensaje de la API en vez del texto crudo de Dio.

### Orden del listado
Los pendientes se ordenan por el último movimiento (`FCNF` si existe, si no `FCN`), igual que la consulta del servidor. Si se cambia uno hay que cambiar el otro: la pantalla reordena del lado del cliente y pisa el orden que llega.

### Pruebas
`flutter analyze` sobre `lib/features/modulos/facturacion` antes de entregar. Si el cambio toca la API, correr también `npx jest src/modules/cfdi` en `ioe-api`.


## Documentación por módulos
- Base de módulos: `docs/modules/base_modulos/AGENTS.md` (README: `docs/modules/base_modulos/README.md`)
- Core y seguridad: `docs/modules/core_seguridad/AGENTS.md` (README: `docs/modules/core_seguridad/README.md`)
- Punto de venta: `docs/modules/punto_venta/AGENTS.md` (README: `docs/modules/punto_venta/README.md`)
- Ordenes de trabajo: `docs/modules/ordenes_trabajo/AGENTS.md` (README: `docs/modules/ordenes_trabajo/README.md`)
- Inventarios: `docs/modules/inventarios/AGENTS.md` (README: `docs/modules/inventarios/README.md`)

## Reglas estrictas
- Regla principal de nuevos módulos: para cualquier módulo nuevo, backend debe respetar regla legacy de acceso (`admin` acceso total; resto de usuarios solo por sucursal autorizada según `USUARIO.SUC` y/o `USR_MOD_SUC`). Frontend debe consumir rutas/endpoints del módulo bajo esa regla y enviar contexto de sucursal cuando aplique.
- No tocar lógica de negocio ni flujos de autenticación sin confirmación.
- No cambiar versiones de dependencias ni agregar nuevas sin permiso.
- No eliminar pantallas, rutas o providers sin confirmación explícita.
- No editar `assets/.env` ni exponer secretos.
- Evitar comandos destructivos.

## Refactors
- Hacerlos incrementales y por feature.
- Conservar convenciones: `*_api.dart`, `*_models.dart`, `*_providers.dart`, `*_page.dart`.
- Respetar la estructura de `lib/core`.

## Cambios estructurales
- Mover features o renombrar rutas requiere aprobación previa.
- Actualizar `lib/core/router.dart` al agregar rutas.
- Mantener coherencia de `AuthController` y guard de rutas.

## Cambios de dependencias
- Requieren aprobación y justificación técnica.

## Logica critica
- `AuthController`, refresh de tokens, interceptores Dio y guard de router.

## Documentacion viva obligatoria
- Cada cambio funcional debe reflejarse en el README/AGENTS principal y en los README/AGENTS del módulo afectado (app y API) en el mismo trabajo.
- Cambio material / Merma (2026-04-22): la nueva ORD derivada debe quedar sin colaborador asignado y la UI/PDF deben mostrar la diferencia contable real basada en `CTD_C_M`/importe sellado, no la diferencia por `CTD` completa.
- Punto de venta / Cambio forma de pago REQF (2026-06-18): al cambiar forma de pago, si el folio tiene `REQF=1` y `AUT=VF`, backend re-sincroniza `FAC_SVR_SHAP/FACT_TICKET_SHP` vía `sp_fact_sync_folio_vf`; la UI muestra trazabilidad `facturacionSync` en el snack de confirmación.
- Punto de venta / Cambio forma de pago (2026-06-26): el panel muestra filtros admin de `Sucursal` y `OPV` en cascada; backend acepta `suc/opv` en `GET /formas-pago/cambios/today` para admin y permite actualizar filas fuera del `OPVM` del usuario solo bajo contexto admin + supervisor `SUPERPV`.
- Punto de venta / Caja General - Entrega OPV (2026-06-18): la vista de entrega deshabilita refresco mientras carga para evitar consultas simultáneas al sync de OPV.
- DEV_PROVD / Tabla de artículos (2026-09-03): sustituir tarjetas por tabla horizontal con ART, UPC, Descripción, Motivo, Cantidad, Disponible, Costo, Importe, Lote, Caducidad, Evidencia y Acciones.
- DEV_PROVD / Edición y evidencia (actualizado 2026-09-12): en borrador, Acciones muestra iconos directos Editar y Eliminar; Editar usa un panel compacto de 520x330, precarga cantidad, motivo, lote y caducidad, y no ofrece agregar/cambiar fotografía por artículo. La evidencia se gestiona únicamente a nivel documento.
- DEV_PROVD / PDF (2026-09-14): la tabla de artículos impresa omite UPC y presenta únicamente la descripción del motivo, sin anteponer su clave `DEV-xx`.

## Edición de cuenta Quadrum por RFC (2026-10-12)

Pantalla CSD incorpora acción Editar Quadrum sobre certificado activo. API `PATCH /cfdi/csd/:rfc/quadrum` exige JWT y AdminOnlyGuard, modifica sólo usuario/contraseña PAC, cifra contraseña y limpia caché del RFC. Contraseña omitida se conserva sólo con mismo usuario; cambiar usuario exige contraseña nueva. No recargar CER/KEY ni activar un RFC al editar cuenta. No registrar secretos en auditoría/respuestas. Desplegado en API 900b625 / App 9a72b96; UAT administrativa de guardado pendiente para cuenta verificada.


## Activación JIFJ y UAT vigente (2026-10-13)

Actualización 2026-10-13: titular autorizó habilitar JIFJ4704238T5 para FACTURA; cuenta admitida y DF05-20261013-VF-0008 timbrado. Tres RFC comerciales habilitados sólo para FACTURA, con un caso timbrado por emisor; NC/REP/cancelación y RFC de pruebas bloqueados. No reenviar documentos con UUID por errores de PDF/correo. Pendientes de representación, entrega, consulta SAT y aceptación funcional; seguir QUADRUM_PRODUCCION_SEGUIMIENTO.md y actas del módulo. Rechazos históricos no describen estado vigente de JIFJ.


## Consulta SAT Quadrum (2026-10-13)

Corrección exclusiva de API: obtiene_status_sat selecciona nombres de credenciales según WSDL de producción/desarrollo. Contrato HTTP Flutter y UI sin cambios. Código local validado; despliegue y consulta real pendientes. Seguimiento canónico en ioe-api/docs/modules/cfdi/QUADRUM_POST_TIMBRADO_CORRECCION_SEGUIMIENTO.md.


## Quadrum sin límite de sucursal (2026-10-14)

Excepción autorizada por titular: operación documental de API Quadrum deja de limitar por sucursal; valida RFC emisor del documento y cuenta/CSD propios. JWT y permisos administrativos permanecen. Sin cambios de contrato HTTP ni Dart; selección de sucursal en listado es filtro comercial. Acta canónica en ioe-api/docs/modules/cfdi/QUADRUM_DF06_VF0007_20261014.md.


## Despliegue conjunto con todos los cambios (2026-10-14)

Instrucción del titular: cada pase productivo debe incluir backend y frontend juntos, con commits de todos los cambios de fuente/documentación pendientes en ambos repositorios. Integrar historias locales/remotas/servidor sin descartar modificaciones; preservar secretos/entornos y respaldos fuera de Git. Validar y registrar ambas versiones en imagen/postflight. No hacer un pase sólo de API como sustituto del despliegue conjunto.


## Cancelación Quadrum sin bloqueo de habilitación (2026-10-29)

API incorpora localmente validación de cancelación independiente de listas RFC/flujo y bandera de emisión. Flutter conserva confirmación de operación y contrato HTTP; no se modifica Dart para resolver este bloqueo interno. Referencia canónica: ioe-api/docs/modules/cfdi/QUADRUM_CANCELACION_SEGUIMIENTO_20261029.md. Despliegue conjunto y UAT fiscal pendientes; no interpretar pruebas offline como cancelación efectiva. Notas de soporte descartadas por titular.

## Arquitectura de fechas compartida (2026-11-04)

Usar lib/core/time/business_datetime.dart y [contrato coordinado](../ioe-api/docs/CONTRATO_FECHAS_CDMX.md). BusinessDateTime contiene componentes comerciales, no representa epoch; no aplicar toLocal/toUtc ni serializar su calendar directamente con Z. UtcInstant exige zona explícita. Nuevos campos deben declarar semántica. API/App/DDL/TZ se activan juntos en mantenimiento; no presentar integración local como corrección preventiva ya desplegada.

## Contrato CDMX activo (2026-11-05)

Prevención desplegada junto con DDL/TZ en IOELOCAL; acta canónica ioe-api/docs/ACTIVACION_CDMX_20261105.md. No volver a aplicar manifiesto BEFORE ni reparación FCNC: estado es AFTER. Funciones experimentales de créditos/entidades fiscales requieren su activación propia; DevelopmentBusinessGuard y Env.developmentBusinessEnabled mantienen aislamiento productivo.


## Tiempo de espera de sesión — preproducción (2026-12-08)

Tiempo de espera de sesión integrado en fuente local de preproducción: administrador roleId 0 configura política Global; actividad y cierre coordinados con API. Requiere API y esquema compatibles; validación integrada y UAT pendientes.


## Ventas: acceso y validación local (2026-12-11)

Ventas: providers, búsquedas y exportaciones exigen R efectiva del par `MOD_VENTAS`/`MOD_VENTAS` antes de llamar la API. Guardar porcentajes exige R+U y conserva además la autorización de negocio `puedeModificarPorcentajes` devuelta por API. La selección de sucursales continúa usando el listado autorizado de API; porcentajes guardados se sincronizan al recibir proyección. Pruebas locales; UAT física fuera del porcentaje y de la lista de pendientes por instrucción del titular.


## Material de Flutter (2026-12-11)

Home, router y ventas usan `package:flutter/material.dart`, compatible con las localizaciones y temas de `MaterialApp`; no mezclar con widgets de `material_ui`. Validación local con prueba de widget y hot reload; UAT de ventas pendiente.

## Permisos CRUD por Grupo Front (2026-12-12)

- La configuración vive en Grupos (Front), por par único módulo Front asignado + módulo Backend; par nuevo queda inactivo y con R/C/U/D falsos.
- El guardado envía `expectedPermisos`. Mantener catálogo Backend y separar CRUD de `USR_MOD_SUC`/alcance de sucursales.
- La opción/ruta/página Flutter `Permisos por Rol (Backend)` y sus llamadas mutables se retiraron. No volver a agregar sin solicitud. Tres GET API antiguos de permisos por rol/Backend siguen deprecados y solo lectura; Flutter no los consume.
- El editor consulta matriz y snapshot con GET `/access/grupos-front/:id/permisos-crud`; todas las escrituras Flutter usan PUT `/access/grupos-front/:id/permisos-crud-front`, que calcula la unión Front→Backend en API. No agregar caller Flutter para PUT legacy sin sufijo. Los GET de compatibilidad se conservan hasta completar inventario de consumidores HTTP externos. La adopción por módulo se registra en el plan CRUD; validación local no prueba UAT ni despliegue.

## Seguridad Auth/Usuarios — corte local (2026-12-13)

- `POST /auth/change-password` mantiene el contrato Flutter actual. API redacta `currentPassword/newPassword` en auditoría global antes de serializar metadata; prueba unitaria pasó, persistencia DB pendiente.
- Cambios de usuario siguen sincronizando cuentas CAJAS con `PV_OPV`; no dependen del envío `SYNC_BIOMETRIA` retirado en API. No agregar lógica de permisos CRUD/sucursal al formulario de Usuarios.

## CRUD Front por sucursal — Conteos/Inventarios (2026-12-18)
- Leer permisos por cada pareja Front/Backend usada; no reutilizar `conteos` para ocultar/mostrar acciones de `datcontctrl` o `datdetsvr`.
- Botones: lectura/exportación dependen de R; carga de filas C; edición/sincronización U; eliminación D. La sincronización desde Capturas exige también R del par `DAT_CONT_CAPTURA`/`capturas`.
- Poblar selector solo con UMS `DAT_JAA_ALM`, excepto acceso total explícito devuelto por API. `SUC=000` no es selección global.
- API sigue siendo autoridad final. No inferir permisos desde rol o esconder solo en UI. `datestord` no tiene contrato Front local; sus cinco rutas directas requieren ADMIN y acceso total explícito en API. Si aparece caller de módulo, exigir contrato Front comprobado antes de añadir grants.

## Catálogo de almacenes MB51/MB52

`Mb51Api.getAlmacenes` y `Mb52Api.getAlmacenes` llaman `GET /dat-almacen/consulta/DAT_JAA_MB51` y `GET /dat-almacen/consulta/DAT_JAA_MB52`, respectivamente. La API valida R y scope de sucursal del Front correspondiente. El catálogo conserva respuesta lista y campos `ALMACEN`, `DESCRIPCION`, `ACTIVO`, `FCNR`; `ACTIVO` puede ser nulo o falso.

Antes de llamar API, los providers MB51 requieren R efectiva en los pares `DAT_JAA_MB51`/`datmb51`, `DAT_JAA_MB51`/`datart` y `DAT_JAA_MB51`/`dat-cmov`; MB52 requiere `DAT_JAA_MB52`/`datmb52` y `DAT_JAA_MB52`/`datart`. Mantener la validación de sucursal en API. El catálogo compartido se consume por la ruta contextual MB51. Las rutas genéricas `/dat-cmov` y `/dat-almacen` requieren `ACCESO_TOTAL` explícito; no son rutas abiertas por tener JWT.
