# IOE App

## Editor de jerarquías JRQ — desarrollo local

La ruta `/catalogo/jerarquias`, disponible desde DAT_ART, administra seis contenedores con búsqueda, filtro de padre, paginación, exportación y plantilla. La previsualización y aplicación se hacen por hoja; el API controla R/C/U. La pantalla no ofrece borrado ni edición individual. El acceso usa `DAT_JAA_CAT`/`jrq`; no aplica permiso de sucursal porque los seis maestros son globales. UAT física pendiente. Ver [plan](../../docs/jerarquias_jrq/PLAN.md), [seguimiento](../../docs/jerarquias_jrq/SEGUIMIENTO.md) e [inventario BD](../../docs/jerarquias_jrq/INVENTARIO_BD.md).

## Gestión de crédito / clientes (2026-11-07)

El módulo `GES_CRED` abre mantenimiento de clientes con `L_CRED` editable; `FACTURA_MTTOCLIENTE` conserva la misma pantalla sin ese campo. La API verifica acceso a `GES_CRED` antes de modificar el límite y conserva las reglas existentes de sucursales.

> C01 retirado de master productivo el 2026-11-05; desarrollo preservado en feature/lealtad-c01-preservado-20261105. Fechas comerciales se presentan sin convertir zona del dispositivo.

## C01 y fecha de cotizaciones (2026-10-23)

Panel permite **Consultar lealtad** sobre folio existente; diálogo permite reintentar el mismo GET con diagnóstico seguro, sin crear otra cotización. FCN se presenta en hora local al recibir ISO UTC. [Causa, contrato y validación](../ioe-api/docs/modules/punto_venta/LEALTAD_C01_DIAGNOSTICO_20261023.md). Cuatro pruebas enfocadas y análisis Dart pasaron; UAT real depende de la conexión HTTPS de recompensas.

## Configuración de créditos: base de desarrollo (2026-10-20)

Integrados engrane ADMIN en Empresas, página por segmentos con regla de créditos, alcance empresa/sucursal, herencia null y versiones. Captura CR consulta saldo/regla y conserva cuatro decimales; API prevalida antes de procesar y SQL revalida al cerrar. [Contrato y pruebas](../ioe-api/docs/modules/punto_venta/CREDITOS_CONFIG_DESARROLLO.md). Análisis limpio, 27 pruebas Flutter y hot reload verificados. Debug admite API_BASE_URL_DEV para destino aislado; sin cambiar .env ni conexión release. UAT autenticada y despliegue pendientes.

Fecha FCNPGOCRED es permanente una vez fincada por pago que liquida crédito. Devoluciones parciales/totales y liquidaciones posteriores conservan fecha original; saldo actual se obtiene de contabilidad.

## Fecha de proceso de punto de venta y facturación — 2026-10-15

La UI consume la fecha local de México generada por API para folios CP/CA/VF, cierres, devoluciones/MB51 y controles CFDI. Las fechas explícitas de negocio conservan el valor capturado; no cambia el contrato Flutter.

## DEV_PROVD / Devoluciones a proveedor (2026-08-28)

- Feature `lib/features/modulos/devoluciones_proveedor` y ruta `/modulos/devoluciones-proveedor`.
- Incluye alta, artículos, motivos/evidencias, autorización, consolidación y salida física contra `/devoluciones-proveedor`.
- El filtro replica el proveedor de Órdenes de compra (`ID - nombre`, orden numérico) y presenta los estatus operativos solicitados; `NO ACEPTADA` es el alias visible de `RECHAZADA` y `RECIBIDA` es un estado operativo real posterior a `EN_TRANSITO`.
- La creación obtiene Sucursal de `DAT_SUC`, excluyendo `000`, replica el formato numérico de Proveedor del listado y habilita Crear al elegir sucursal, proveedor y tipo; Observaciones es opcional.
- El detalle conserva acciones únicamente en BORRADOR para capturar artículos y enviar; los documentos enviados se visualizan sin Autorizar/contabilizar, Rechazar ni columna Acciones.
- Nueva devolución no muestra captura de O.C.; permite indicar una recepción de mercancía o dejarla vacía para una devolución manual. Cuando existe recepción, el detalle carga sus artículos en tabla.
- Importar Excel exige las columnas `ART`, `DESC` y `CTDA`; rechaza encabezados incompletos, descripciones vacías y cantidades inválidas o no positivas indicando la fila correspondiente.
- Los artículos muestran Editar y Eliminar directamente en Acciones, sin una acción independiente para agregar evidencia por artículo. En importación, el costo se obtiene de `DAT_ART.CTOP` y la respuesta actualiza el importe del renglón y el total superior.
- En devoluciones por recepción, marcar/desmarcar sincroniza inmediatamente los detalles del documento; Enviar a autorización se habilita al existir selección y solo incluye esos artículos. La evidencia es única para todo el documento.
- La captura posterior del artículo usa un diálogo compacto y no muestra campo Observaciones.
- El listado replica Órdenes de compra; el ojo solo visualiza y cada transición solicita confirmación antes de ejecutar, incluido Rechazar después de capturar su motivo.
- El AppBar incluye Envíos consolidados para consultar los envíos y registrar, previa confirmación, la salida de los que estén `CONSOLIDADO`.
- El listado permite filtrar documentos por una fecha exacta seleccionada desde calendario.

Frontend Flutter del ecosistema IOE. Consume `ioe-api` para autenticación, maestros, inventarios, control de cuentas y punto de venta.

> Consulta otros README/AGENTS solo si la tarea lo exige; evita cargar contexto extra innecesario.

## Planteamiento funcional
- Inventarios / Recepcion de mercancias (2026-08-11): feature `lib/features/modulos/recepciones` para `DAT_REC`, con pendientes, captura fisica, autorizacion administrativa, historico, indicadores y carga masiva.
- DAT_REC / Pedidos pendientes: inicia sin resultados y filtra por O.C., proveedor, fecha o sucursal obtenida de `DAT_SUC` según permisos, sin `000`.
- DAT_REC / Proveedor: dropdown ordenado y acción para limpiar todos los filtros.
- DAT_REC / Detalle por jerarquías (2026-08-18): la captura permite usar de forma independiente `DEP/SDEP/CLS/SCLS/SCLS2/SPH/CYL/ADIC` (con cascada opcional), una vista agrupada con cantidades e importe, y el Encargado puede enviar toda la mercancía como `RECHAZADO` a Inventarios indicando el motivo.
- DAT_REC / Cierre documental (2026-08-18): el tipo de recepción calculado queda bloqueado; el formulario admite múltiples folios, guía alfanumérica con signos, Paquetería y Observaciones.
- DAT_REC / Revisión del Jefe (2026-08-18): en recepción `VALIDADO`, el Jefe edita datos documentales y costo por artículo; `Rechazar` devuelve la O.C. a sucursal como `PROCESADO` conservando un borrador para nueva revisión.
- DAT_REC / Borrador automático: la captura del Encargado actualiza el borrador del servidor al editar cantidades, calidad y datos documentales, y recupera esos avances al volver a abrir la O.C.
- Órdenes de compra / Filtro (2026-08-20): para Jefe y Analista de Inventarios se oculta únicamente el estatus `PARCIAL`; los demás perfiles conservan el catálogo completo.
- Órdenes de compra / Rechazadas (2026-08-21): el Jefe de Inventarios puede consultar `RECHAZADO`, cancelar la orden o modificar únicamente la cantidad de sus renglones; el estado proviene del rechazo registrado en Recepción de mercancías.
- Órdenes de compra / Devolución (2026-08-21): `Devolver a sucursal` solicita motivo, cambia la O.C. rechazada a `PROCESADO` y la deja disponible para una nueva revisión del Encargado.
- Órdenes de compra / Validadas (2026-08-21): el catálogo del Jefe incorpora `VALIDADO` y permite consultar las O.C. pendientes de contabilización en Recepción de mercancías.
- Órdenes de compra / Cancelación validada (2026-08-21): el botón `Cancelar` se habilita para el Jefe en `VALIDADO`; tras confirmar, la recepción queda `CANCELADO` y la O.C. se muestra como `ANULADO` si aún no generaron movimientos.
- Facturación / Timbrado CFDI con Quadrum (2026-09-14 a 2026-10-10): pantallas `/facturacion/csd` y `/facturacion/pruebas`; panel de correo `/facturacion/correo` preparado para Gmail API. DDL de correo aplicado en `IOELOCAL`; faltan backend activo, consentimiento OAuth, prueba controlada y UAT. La pantalla de Facturify no se modificó. Detalle en la sección «Facturación CFDI con Quadrum».
- Centralizar operación administrativa (maestros y permisos) y operativa (inventarios, catálogos, cotizaciones y consultas).
- Mantener UI desacoplada de persistencia usando contratos HTTP definidos por `ioe-api`.
- Garantizar navegación protegida con sesión JWT y refresh.
- Regla principal para módulos nuevos: cada módulo nuevo debe operar con regla legacy de acceso (`admin` acceso total; resto de usuarios por sucursal autorizada según `USUARIO.SUC` y/o `USR_MOD_SUC`). La definición/consumo de rutas y endpoints debe construirse bajo esa regla desde el inicio.
- Punto de venta / Pago de Servicios (2026-04): la salida operativa de folios pagados utiliza `ESTA='CERRADO_PS'` (con lectura compatible de históricos en `TRANSMITIR`).
- Punto de venta / Pago de Servicios (2026-05-06): en detalle de adeudos PS, `Ver registros` y `Asignar referencia` se muestran en una sola línea para evitar superposición visual.
- Punto de venta / Pago de Servicios (2026-05-22): en voucher PS (pantalla de pago y reimpresión), el renglón `IMPD` usa importe por comprobante en vez del total de transacción.
- Punto de venta / Pago de Servicios (2026-07-24): se documenta corrección backend/BD para persistir `IMPD` por comprobante en pagos PS mixtos; frontend muestra cada cheque con su importe individual.
- Punto de venta / Cotizaciones cierre mixto (2026-05-14): en pago de cotizaciones, `CREDITO` y `DEUDOR` no se mezclan con otras formas; formas no `EFECTIVO` no pueden exceder pendiente en orden de captura y solo `EFECTIVO` puede exceder para calcular cambio.
- Punto de venta / Cotizaciones rehidratacion de pago pagado (2026-06-18): al reabrir `/punto-venta/cotizaciones/:idfol/pago` con folio `PAGADO/MB51PROCES`, la UI rehidrata formas persistidas desde `GET /pv/cotizaciones/:idfol/cierre/print-preview` para mostrar `Pagos/Faltante/Cambio` correctos.
- Punto de venta / Devoluciones regla simplificada (2026-05-22): devolución parcial solo cuando el ticket origen es `EFECTIVO` único; si origen es mixto o no-efectivo, la devolución debe ser total y respetar cada forma de pago origen.
- Punto de venta / Devoluciones forma original (2026-07-06): pago devolución mantiene sección no editable y debe reflejar `TARJETA CREDITO` desde `formasSugeridas` backend, conservando referencia del origen.
- Facturación / Mantenimiento y validación cliente (2026-04-06): al editar datos fiscales de cliente se conserva la `SUC` original del registro; el frontend ya no envía `SUC` en la edición desde validación.
- Facturación / Edición fiscal por folio (2026-07-30): el diálogo de validación guarda por `PATCH /facturacion/:idFol/cliente-fiscal`; mantenimiento general conserva `PATCH /factclientshp/:id`.
- Ordenes de trabajo / Asignar (2026-04-21): el catálogo de colaboradores se consulta por `DAT_LAB.SUC` del laboratorio asignado a la ORD; tanto la selección en grilla como el modal de relación rechazan mezclar ORDs con laboratorios de sucursales distintas.
- Ordenes de trabajo / Consulta estado (2026-04-23): el panel conserva filtros aplicados por modo, añade columna `OPV` con nombre tomado de `USUARIO`, expone nuevo módulo solo lectura `/taller/ordenes-trabajo/estado` para `admin`/`jefe taller`/`analista`, captura `HR_ENT` en máscara `HH:MM` dentro del detalle y refuerza la etiqueta (`FCNS`, cliente grande y QR con más padding).
- Ordenes de trabajo / Consulta estado (2026-06-18): en el detalle de ORDs con `ESTSEGU=11`, el modal agrega `Imprimir evidencia` para generar PDF con cabecera, detalle, folio de entrega y firma capturada en el folio.
- Ordenes de trabajo / Incidencia (2026-04-07): el flujo de regreso por incidencia valida `ESTSEGU=8` con colaborador asignado y confirma transición a `ESTSEGU=9` (pendiente recibir en analista); la recepción en tienda resuelve `9.1/9.2` según `TIPOM`.
- Ordenes de trabajo / Cambio material y Merma (2026-04-08): el modal opera con semáforo interno `selCtrlOrd` (`NULL/0/13/14/15`) y flujo `Crear Nueva ORD -> Solicitar autorización -> Retrabajo (opcional) -> Autorizar` como cierre final; muestra resumen enriquecido de origen + captura derivada con `Subtotal/IVA/Total`, `Diferencia económica` y `CTD_C_M` (`1|0.5`).
- Ordenes de trabajo / Cambio material y Merma (2026-04-09): el cálculo mostrado en captura toma fiscalidad del folio origen (`REQF/RQFAC`, `AUT/ORIGEN_AUT`) además de `DAT_SUC.IVA_INTEGRADO`, corrigiendo casos donde `PV_CTR_ORDS.RQFAC` está `NULL`.
- Ordenes de trabajo / Cambio material y Merma (2026-04-19): se agrega botón `Crear Nueva ORD` para insertar staging de preparación; mientras no exista ese registro temporal se ocultan campos/botones de captura.
- Ordenes de trabajo / Cambio material y Merma (2026-04-19): la captura temporal puede recapturarse también con `selCtrlOrd=15` antes de volver a solicitar autorización.
- Ordenes de trabajo / Cambio material y Merma (actualizado 2026-07-24): la captura compara precio histórico propio de la ORD contra `DAT_ART.PVTA`, permite misma ART y aplica la fracción `CTD_C_M` más IVA según `DAT_SUC`/folio.
- Ordenes de trabajo / Cambio material y Merma (2026-04-21): `Solicitar autorización` solo mueve a `selCtrlOrd=14`; `Retrabajo` devuelve a `15`; `Autorizar` queda visible solo para `admin`, `ANALISTA_INV` e `INVJEF` y ejecuta el cierre final del proceso.
- Ordenes de trabajo / Cambio material y Merma (2026-04-22): la captura de `Nueva ORD` vuelve a mostrar `Diferencia` y leyenda `Saldo a favor/en contra` según el artículo seleccionado y el cálculo homologado del backend.
- Ordenes de trabajo / Cambio material y Merma (2026-06-17): `Subtotal` e `IVA` de la ORD original se calculan desde `PVTAT base` y la impresión deja ese campo con la misma etiqueta.
- Ordenes de trabajo / Cambio material y Merma (2026-06-17): `CTD_C_M` depende de `CTD` original (`1` -> `1|0.5`, `0.5` -> `0.5`) y la diferencia económica compara el total original prorrateado contra el total de la nueva ORD.
- Ordenes de trabajo / Cambio material y Merma (2026-07-09): al autorizar, la UI muestra mensaje específico si la API responde error genérico; backend corrige colisión de `DAT_CTR_DOC.DOC` al asentar diferencia contable.
- Ordenes de trabajo / Panel ORDs (2026-04-21): `ANALISTA_INV` e `INVJEF` participan en revisión de cambio/merma (`selCtrlOrd=14`); la visibilidad efectiva del panel queda gobernada por matriz de flujos en backend.
- Ordenes de trabajo / Garantía (2026-04-29): se restituye el módulo de entregadas/garantía en Home; en ese panel solo se habilita `Ver detalle` para `admin` y `JEF_TALLER`, el detalle mantiene `Guardar cambios` para comentario y `Garantía` confirma transición `11 -> 9.3`. En `9.3` aparece solo el botón `Aplicar merma o cambio` para elegir `TIPOM` (1/2) y `MOTR`, continuando el flujo existente de `9.1/9.2`.
- Ordenes de trabajo / Recepción laboratorio externo (2026-05-01): `Recibir en taller` permite a `ANALISTA_ORD/ANALISTA` recibir únicamente ORDs de laboratorio externo; en ese caso la transición es `ESTSEGU 5 -> 10` (pendiente entrega cliente), mientras laboratorio interno conserva `5 -> 7`.
- Ordenes de trabajo / Envío y recepción laboratorio externo (2026-05-03): `Enviar a taller` ahora mueve ORDs con `DAT_LAB.UBILAB='EXTERNO'` a `ESTSEGU=9` (pendiente recibir en analista), manteniendo `3 -> 5` para interno; `Recibir en taller` para `ANALISTA_ORD/ANALISTA` valida flujo `9` en externo y aplica `9 -> 10`.
- Ordenes de trabajo / Matriz persistente de visibilidad (2026-05-03): la visibilidad por flujo/rol en panel ORDs se controla desde backend con `dbo.DAT_JAO_ORD_FLUJO_VIS` para módulo `DAT_JAO_ORD`.
- Datos Maestros / Visualización por ROLL en ORD (2026-05-03): menú en maestros `Visualizacion por ROLL en ORD` con filtros por `ROLL` y `ESTSEGU`; formulario usa combos desde `ROL` y `DAT_EST_ORD`, `MODULO` bloqueado y `ORDEN` automático.
- Datos Maestros / Módulos Front unificado (2026-05-04): se retira el acceso directo `/#/masterdata/datmodulos` del menú de maestros y el mantenimiento de módulos se atiende desde `/#/masterdata/access/mod-front` usando el mismo CRUD de `datmodulos`.
- Datos Maestros / Enrolamiento Front por usuario (2026-05-04): nuevo acceso `/#/masterdata/access/enrolamiento-front-usr`; la visualización de módulos en Home prioriza reglas activas por usuario (`USR_GRUPMOD_FRONT`) y usa rol (`ROL_GRUPMOD_FRONT`) solo cuando usuario no tiene asignaciones.
- Datos Maestros / Enrolamiento Front por usuario (2026-05-04): el formulario incorpora filtros por `Sucursal` y `Departamento` para acotar la lista de usuarios disponibles en el dropdown.
- Datos Maestros / Acceso por sucursal (2026-05-04): en `/#/masterdata/access-reg-suc` se agregan dropdowns `Sucursal (usuario)` y `Departamento` tanto en el filtro del CRUD como en el popup de vinculación para acotar módulos front/usuarios y el listado de registros.
- Datos Maestros / Acceso por sucursal (2026-05-06): el filtro `Departamento` en `/#/masterdata/access-reg-suc` opera por coincidencia de `departamento de usuario OR departamento del módulo`; el dropdown usa unión de departamentos en lugar de intersección.
- Datos Maestros / Usuarios y Empresas (2026-06-25): `/#/masterdata/empresas` administra prefijos de correo por empresa; el CRUD de usuarios compone correo como usuario + prefijo, filtra roles por departamento, oculta Nivel y sugiere consecutivo de cajas desde `PV_OPV.IDOPV`.
- Datos Maestros / Entidades fiscales (2026-10-21): `/#/masterdata/entidades-fiscales` permite a ADMIN mantener RFC/tipo de persona/datos fiscales y vínculos por sucursal/vigencia; candidatos actuales se muestran pendientes de validación. La promoción coordinada de Flutter, API y SQL se registra en [control universal](../ioe-api/docs/CONTROL_CAMBIOS_DESARROLLO_PRODUCCION.md).
- Ordenes de trabajo / Panel ORDs (2026-05-06): `ANALISTA_INV` e `INVJEF` ya no reciben bloqueo al cargar catálogo de asignados del panel.
- Ordenes de trabajo / Panel ORDs (2026-05-06): el listado operativo de inventarios vuelve a depender de la cola backend `selCtrlOrd=14` en `sp_ordenes_trabajo_panel`.
- Ordenes de trabajo / Panel ORDs multi-sucursal analista (2026-05-22): al seleccionar una sucursal explícita permitida (ej. `DF14`), usuarios `ANALISTA_ORD/ANALISTA` con acceso multi-sucursal deben visualizar ORDs recientes de esa sucursal; backend evita recorte adicional por `HOME_SUC`.
- Ordenes de trabajo / Validación y edición multi-sucursal por IORD (2026-05-29): validaciones por código (`*/validar`) y guardado de detalle envían `suc` de contexto cuando existe; evita bloqueo falso de acceso al operar ORDs de sucursal alterna permitida (ej. `DF14`) con usuario de home `DF04`.
- Ordenes de trabajo / Cambio-merma integridad artículo-descripción (2026-05-29): la UI de captura evita fallback de descripción original cuando el artículo nuevo es diferente; la nueva ORD debe reflejar el artículo/descripción solicitados desde UI y no heredar datos de merma/cambio en la ORD derivada.
- Ordenes de trabajo / Contexto sucursal en validaciones por código (2026-05-30): la UI de acciones directas y panel ya no envía por defecto `USUARIO.SUC` cuando no existe sucursal operativa explícita; evita rechazos falsos en ORDs de sucursales permitidas por `USR_MOD_SUC`.
- Ordenes de trabajo / ORDs derivadas cambio-merma (2026-05-22): al `Recibir en tienda`, una ORD nueva derivada de cambio/merma debe continuar flujo normal `9 -> 10` (pendiente entrega cliente); el remapeo a `9.1/9.2` queda reservado para incidencias de la ORD original.
- Datos Maestros / Puestos migrado a ROL (2026-05-05): el formulario de usuarios ya no envía `IDPUESTO`, `/#/masterdata/puestos` opera como acceso de compatibilidad hacia `roles`, y los catálogos de cargos toman datos desde `ROL`.
- Entorno dev API (2026-05-14): para ejecución local en web/desktop, la base URL de desarrollo usa `http://127.0.0.1:3000` y en Android emulator `http://10.0.2.2:3000`.
- Merma / Admin full acciones (2026-05-27): en `DAT_JAA_MERM`, el perfil admin (`IDROL 0/1` o `username=ADMIN`) debe mostrar acciones completas de gestión/detalle para validaciones (`Nuevo`, `Revisar`, `Contabilizar`, `Anular`, `Detalle documento`, `Imprimir etiqueta`) y no quedar restringido al modo solo impresión en documentos contabilizados.
- Merma / Botón detalle en abiertos-pendientes (2026-05-27): en la vista `Gestión de merma`, documentos en estado `ABIERTO` o `PENDIENTE` muestran acción `Detalle documento` para abrir captura completa y poder agregar/eliminar artículos.
- Merma / Retiro botón consulta (2026-05-27): se retira acción `Ver en consulta` en pantalla de `Gestión de merma` y en la vista de `detalle documento`.
- Punto de venta / Gestión de promociones (actualizado 2026-05-13): acceso principal desde Home con módulo front `PV_PROMO_GES` hacia `/#/promociones` (se mantiene compatibilidad de redirección desde `/#/punto-venta/promociones`). Pantalla en `lib/features/modulos/punto_venta/promociones/*` con CRUD/configuración y filtros por estado, sucursal y tipo de promoción.
- Inventarios / Merma (2026-05-15): nuevo feature `lib/features/modulos/merma/*` con rutas separadas `/modulos/merma/gestion`, `/modulos/merma/auditoria`, `/modulos/merma/consulta` y `/modulos/merma/reportes`; Home resuelve `DAT_JAA_MERM` hacia gestión de merma y permite consultar soporte/etiqueta QR/barcode desde consulta.
- Inventarios / Merma (2026-05-18): regla de captura actualizada para permitir el mismo artículo en un mismo documento cuando el motivo de merma sea distinto; el bloqueo queda solo para duplicado exacto de artículo con el mismo motivo.
- Inventarios / Merma (2026-05-20): en gestión/detalle se expone área responsable por renglón (`DET_ART_MERMA.AREAM`) y en alta/edición se permite adjuntar evidencia fotográfica desde PC/móvil; la evidencia viaja en `eviM` (data URL) y se previsualiza en la columna `Evidencia`.
- Inventarios / Merma (2026-05-20): `AREAM` se captura como texto libre desde el modal de artículo, se conserva al editar y se visualiza como columna en la tabla de detalle.
- Inventarios / Transferencias entre sucursales (2026-06-09): nueva feature `lib/features/modulos/transferencias` con gestion, detalle, flujo operativo, captura de cantidades liberadas/recibidas y PDF de envio; `DAT_JAA_TRAN` navega a `/#/modulos/transferencias`.
- DAT_JAA_TRAN / Captura recuperable: los editores de cantidades solicitadas, liberadas y recibidas guardan automáticamente sus cambios válidos en el detalle para permitir continuar después de una sesión cerrada por inactividad.
- Inventarios / Reportes traspaso entre sucursales (2026-06-17): `DAT_REP_TRAN` navega a `/#/modulos/transferencias-reportes`; consulta solo despues de filtrar, incluye estatus sin `INCIDENCIA`, oculta notificaciones y muestra detalle de solo lectura.
- Inventarios / Planeacion y sugeridos de compra (2026-07-10): `DAT_JAA_SUG` navega a `/#/modulos/sugeridos`; la primera pantalla queda solo para calculos, no consulta resultados al entrar, muestra sucursales de `DAT_SUC` según permisos, sin `000`, filtra por linea/categoria/marca/tipo de producto, crea O.C. en `ABIERTO` y exporta detalle CSV compatible con Excel.
- Inventarios / Ordenes de compra (2026-07-16): `DAT_ORD_COMP` navega a `/#/modulos/ordenes-compra`; muestra todas las O.C. con filtros, detalle y boton superior de nueva O.C. El modulo de sugeridos ya no muestra ese boton en el AppBar.
- Punto de venta / Gestión de promociones (2026-05-26): sin cambios de payload en frontend; backend de `GET/PUT /promociones/:idProm/configuracion` tolera JWT legacy (`idusuario/userid` y fallback por `username`) y reconoce admin por `roleId/IDROL/idRol` (default `0,1`) para evitar `403 Usuario inválido para resolver sucursales`.
- Punto de venta / Gestión de promociones (2026-05-26): la UI agrega señalización de obligatorios y mensajes de error en formularios del módulo (promoción, tipo-beneficio y configuración), corrige crash de dropdown por duplicados y reemplaza selección de cliente por modal con buscador y selección única.
- Punto de venta / Gestión de promociones (2026-05-26): el selector de cliente usa catálogo completo por sucursal desde backend (base `FACT_CLIENT_SHP` con `ESTATUS=0`, `IDC` como `CLIENTE`) y deduplica por `CLIENTE`.
- Punto de venta / Cotizaciones precio manual vs promoción (2026-05-23): en detalle de cotización, cuando un renglón está en sincronización remota se muestra texto neutro (`Sincronizando ticket...` / `Sincronizando...`) para reflejar proceso general de guardado y no reasignación automática de promoción en UI.
- Punto de venta / Cotizaciones ORD vs precio manual (2026-05-23): en detalle cotización, la asignación/liberación de `ORD` conserva el `PVTA` manual del renglón (sin regreso automático a precio catálogo).
- Notas de documentación viva: este README solo debe cambiarse cuando se agreguen/modifiquen módulos, rutas o datos de arquitectura/base (no para ajustes locales de pantalla). Otros cambios funcionales van al README/AGENTS del módulo afectado.

## Facturación CFDI con Quadrum

Pantallas del camino de timbrado con Quadrum, **separado del de Facturify**. La facturación de siempre no se modificó: estas son pantallas aparte.

### Certificados (CSD)
`lib/features/modulos/facturacion/csd/`, ruta `/facturacion/csd`, módulo `FACTURA_CSD`.

Da de alta el `.cer` y el `.key` de cada razón social. El RFC y el nombre se leen del propio certificado; se capturan el régimen fiscal, el C.P. de expedición, la contraseña de la llave y —opcionales— el **usuario y la contraseña de Quadrum** de esa razón social, porque cada RFC timbra con su propia cuenta del PAC.

La tabla lista los certificados cargados con su vigencia (VIGENTE / POR VENCER / VENCIDO / REEMPLAZADO) y con qué cuenta timbra cada uno. Sirve también para renovar: subir el mismo certificado actualiza el renglón en vez de duplicarlo. Las contraseñas nunca se vuelven a mostrar.

### Facturación pruebas (Sandbox)
`lib/features/modulos/facturacion/Pruebas_api/`, ruta `/facturacion/pruebas`, módulo `FACTURA_PRUEBAS`.

Copia de la pantalla de facturación con las acciones de Quadrum agregadas. La pantalla original (`/facturacion`) sigue intacta.

Cada renglón tiene tres botones al inicio, junto a la casilla:

| Botón | Se habilita cuando | Qué hace |
|---|---|---|
| ⚡ | el RFC emisor tiene CSD cargado y el folio no está timbrado | Timbra con Quadrum |
| ⋮ | siempre | Abre el resto de acciones |
| ⬇️ | el folio ya tiene UUID | Descarga XML y PDF |

El botón ⋮ abre un diálogo con: simular (no gasta timbre ni escribe nada), timbrar, consultar en el PAC, preguntar si es cancelable, cancelar, bajar el acuse, **nota de crédito** y **complemento de pago**.

- **Nota de crédito**: muestra los artículos de la factura con lo que queda por devolver —descontando notas anteriores— y se eligen cantidades con + y −. Los conceptos salen del XML timbrado, no se capturan.
- **Complemento de pago**: solo para facturas a crédito (PPD). Muestra total, cobrado, saldo y qué parcialidad toca; se captura monto, fecha y forma de pago.

Ambos tienen simulación antes de emitir, y listan lo ya emitido con sus descargas de XML y PDF.

En esta pantalla el botón `REALIZAR FACTURA` del diálogo de validación está oculto: ahí se timbra con Facturify y tener los dos caminos abiertos invita a facturar dos veces la misma venta.

El panel de correo está en `/facturacion/correo`, enlazado desde la pantalla Quadrum y restringido a administración. Muestra la cuenta Gmail conectada, permite cambiar nombre remitente, iniciar OAuth, enviar correo de prueba y revisar/reintentar estados del outbox. La dirección remitente es la cuenta Google autorizada. El panel requiere API activa y tablas de correo instaladas; usa `FACTURA_QUADRUM` (`FACTURA_PRUEBAS` se conserva por compatibilidad del catálogo).

### Cómo llegan las pantallas al menú
Un mosaico necesita tres cosas, y si falta una no aparece o no navega: renglón en `MOD_FRONT`, estar ligado a un grupo que el rol pueda leer, y una rama en `_resolveRoute()` de `lib/features/home/home_page.dart` que mapee el código a la ruta. El código Quadrum vigente es `FACTURA_QUADRUM` (`FACTURA_PRUEBAS` permanece por compatibilidad); CSD usa `FACTURA_CSD`. El guard `_hasFacturacionRouteAccess()` también reserva la ruta de correo a administración.


## Arquitectura general
- Enfoque feature-based en `lib/features`.
- Estado con Riverpod.
- Enrutamiento con go_router y guard en `lib/core/router.dart`.
- Cliente HTTP con Dio (`lib/core/dio_provider.dart`).
- Sesión y tokens en `lib/core/auth/auth_controller.dart` y `lib/core/storage.dart`.
- Configuración de conexión en `lib/core/env.dart`.

## Estructura general
- `lib/main.dart`: bootstrap, carga opcional de `.env` en release, health check `/health`, `ProviderScope`.
- `lib/core/`: auth, router, env, cliente Dio, storage y utilidades compartidas.
- `lib/features/home/`: carga de menú por perfil.
- `lib/features/login/`: pantalla de login.
- `lib/features/masterdata/`: roles, deptos, puestos, usuarios, sucursales, datmodulos, accesos, `usr-mod-suc`, `cat-ctas`, `dat_form`.
- `lib/features/modulos/`: inventarios, catálogo `datart`, MB51/MB52, control de cuentas, taller y punto de venta.
- `assets/.env`: variables de entorno para release.
- `test/`: pruebas de widget.

## Documentación por módulos
- Base de módulos: `docs/modules/base_modulos/README.md` (instrucciones: `docs/modules/base_modulos/AGENTS.md`)
- Core y seguridad: `docs/modules/core_seguridad/README.md` (instrucciones: `docs/modules/core_seguridad/AGENTS.md`)
- Punto de venta: `docs/modules/punto_venta/README.md` (instrucciones: `docs/modules/punto_venta/AGENTS.md`)
- Ordenes de trabajo: `docs/modules/ordenes_trabajo/README.md` (instrucciones: `docs/modules/ordenes_trabajo/AGENTS.md`)
- Inventarios: `docs/modules/inventarios/README.md` (instrucciones: `docs/modules/inventarios/AGENTS.md`)

## Tecnologias
- Flutter / Dart
- Riverpod, go_router, Dio

## Pruebas obligatorias
- Antes de entregar cambios ejecutar `flutter analyze` y `flutter test`.
- Si hay cambios coordinados con `ioe-api`, ejecutar también las pruebas del backend (`npm test` en IOE API).

## Ejecucion
- `flutter test`
- `flutter run -d chrome`
- `powershell -ExecutionPolicy Bypass -File .\scripts\build-web-release-safe.ps1`
- `powershell -ExecutionPolicy Bypass -File .\scripts\serve-web-release-local.ps1 -Port 8088`
- `powershell -ExecutionPolicy Bypass -File .\scripts\serve-web-release-local.ps1 -Port 8088 -ApiBaseUrlWeb http://192.168.10.234:8085/api`

## Login web: debug vs release
- Si abres en `localhost:<puerto-aleatorio>` desde `flutter run -d chrome`, estás en modo debug (DDC): es normal ver cientos/miles de requests (`ddc_module_loader.js`, `dart_sdk.js`, `*.dart.lib.js`).
- En producción/release (`flutter build web --release`) no debe aparecer esa cascada; deben verse pocos archivos iniciales (`index.html`, `flutter_bootstrap.js`, `main.dart.js`, `canvaskit.*`, fuentes/assets).
- Si pruebas release en `127.0.0.1:8088`, por defecto no existe proxy `/api`; para login real apunta API explícita con `-ApiBaseUrlWeb` al backend (ejemplo arriba).
- La pantalla de login dispara `GET /health` durante el bootstrap de conectividad.
- Al presionar `Entrar`, la pantalla de login dispara `POST /auth/login`.

- Punto de venta / Cambio forma de pago REQF (2026-06-18): al cambiar forma de pago, si el `IDFOL` tiene `REQF=1` y `AUT=VF`, backend re-sincroniza `FAC_SVR_SHAP/FACT_TICKET_SHP` vía `sp_fact_sync_folio_vf`; si el primer intento no aplica, reintenta con `FORCE=1`; frontend muestra trazabilidad `facturacionSync` en el aviso.

## Documentacion viva
- Mantén este índice y los README/AGENTS de módulo actualizados cuando cambien flujos o contratos.
- Cambio material / Merma (2026-04-22): la nueva ORD derivada debe quedar sin colaborador asignado y la UI/PDF deben mostrar la diferencia contable real basada en `CTD_C_M`/importe sellado, no la diferencia por `CTD` completa.
- DEV_PROVD (2026-09-03): el detalle muestra sus artículos en una tabla horizontal con ART, UPC, descripción, motivo, cantidad, disponible, costo, importe, lote, caducidad, evidencia y acciones.
- DEV_PROVD (actualizado 2026-09-12): en borrador, Editar artículo precarga cantidad, motivo, lote y caducidad en un diálogo compacto, sin botón para agregar o cambiar fotografía por artículo; la evidencia permanece a nivel documento.
- DEV_PROVD (2026-09-14): el PDF omite la columna UPC y muestra en Motivo solo su descripción, sin la clave `DEV-xx`.
- DEV_PROVD (2026-09-05): el listado muestra únicamente el consecutivo del documento, conserva el identificador completo para API/rutas y permite seleccionar varias filas para habilitar el icono permanente de impresión del AppBar; abre un solo PDF carta horizontal y cada documento comienza en una hoja nueva.
- DEV_PROVD (2026-09-07): al crear o visualizar el detalle, el AppBar muestra `Devolución a Proveedor` seguido únicamente del folio posterior al último guion; la clave completa con prefijo de sucursal se conserva internamente para rutas y API.

### Edición de cuenta Quadrum

Administración puede editar usuario/contraseña PAC por RFC desde Certificados (CSD), sin renovar certificado. Endpoint protegido `PATCH /cfdi/csd/:rfc/quadrum`; contraseña actual nunca se devuelve. Guardar cuenta no timbra ni habilita emisores bloqueados. Implementación local del 2026-10-12; ver documentación del módulo para validación y alcance de publicación.


## Consulta SAT Quadrum (2026-10-13)

Corrección exclusiva de API: obtiene_status_sat selecciona nombres de credenciales según WSDL de producción/desarrollo. Contrato HTTP Flutter y UI sin cambios. Código local validado; despliegue y consulta real pendientes. Seguimiento canónico en ioe-api/docs/modules/cfdi/QUADRUM_POST_TIMBRADO_CORRECCION_SEGUIMIENTO.md.
# Documentos públicos OAuth

`web/legal/` contiene presentación, Política de Privacidad y Condiciones del
Servicio de FACTURA QUADRUM - Correo. Login y Home ofrecen enlaces mediante
`LegalLinks`; los documentos se abren con ruta HTTP real, sin fragmento Flutter.
En plataformas sin apertura web se muestra URL copiable. Los archivos forman
parte del build Flutter Web y deben responder públicamente sin JWT/login.



## Quadrum sin límite de sucursal (2026-10-14)

Excepción autorizada por titular: operación documental de API Quadrum deja de limitar por sucursal; valida RFC emisor del documento y cuenta/CSD propios. JWT y permisos administrativos permanecen. Sin cambios de contrato HTTP ni Dart; selección de sucursal en listado es filtro comercial. Acta canónica en ioe-api/docs/modules/cfdi/QUADRUM_DF06_VF0007_20261014.md.


## Flutter Web en Coolify — 2026-10-15

El release web se construye junto con `ioe-api` en la imagen conjunta de Coolify. El build productivo genera `API_BASE_URL_WEB=/api`; Nginx reenvía `/api/` a `erp-api:3001`. Front no se conecta directamente a SQL. API accede a IOELOCAL por red Docker privada; FEDERADA mantiene instancia y acceso independientes. No cambiar `.40:1433`, mounts de almacenamiento, ni puerto de app como parte de un cambio de base. El fallback móvil `192.168.10.234:3001` sigue separado de la configuración Web y no cambia con este rebuild. Fuente y compuertas: `ioe-api/deploy/coolify/README.md`.


## Cancelación Quadrum sin bloqueo de habilitación (2026-10-29)

API incorpora localmente validación de cancelación independiente de listas RFC/flujo y bandera de emisión. Flutter conserva confirmación de operación y contrato HTTP; no se modifica Dart para resolver este bloqueo interno. Referencia canónica: ioe-api/docs/modules/cfdi/QUADRUM_CANCELACION_SEGUIMIENTO_20261029.md. Despliegue conjunto y UAT fiscal pendientes; no interpretar pruebas offline como cancelación efectiva. Notas de soporte descartadas por titular.

## Fechas comerciales compartidas (2026-11-04)

Core incorpora BusinessDateTime/UtcInstant. MB51, PS y conteos conservan calendario comercial recibido sin zona; filtros envían YYYY-MM-DD. API aplica contratos centrales a rutas comerciales. [Contrato coordinado y mantenimiento](../ioe-api/docs/CONTRATO_FECHAS_CDMX.md). Integración local; prevención productiva pendiente del pase conjunto.

## Activación productiva CDMX completada (2026-11-05)

Contrato comercial y guardia global activos. CT/SQL/API/App operan CDMX; migración 75/89 aplicada, versiones coordinadas saludables y 34 muestras reales de medianoche correctas. Código experimental de créditos/entidades fiscales permanece desactivado en producción. [Acta, versiones y reversa](../ioe-api/docs/ACTIVACION_CDMX_20261105.md).


## Tiempo de espera de sesión — preproducción (2026-12-08)

Tiempo de espera de sesión integrado en fuente local de preproducción: administrador roleId 0 configura política Global; actividad y cierre coordinados con API. Requiere API y esquema compatibles; validación integrada y UAT pendientes.


## Ventas: acceso y validación local (2026-12-11)

Ventas: providers, búsquedas y exportaciones exigen R efectiva del par `MOD_VENTAS`/`MOD_VENTAS` antes de llamar la API. Guardar porcentajes exige R+U y conserva además la autorización de negocio `puedeModificarPorcentajes` devuelta por API. La selección de sucursales continúa usando el listado autorizado de API; porcentajes guardados se sincronizan al recibir proyección. Pruebas locales; UAT física fuera del porcentaje y de la lista de pendientes por instrucción del titular.


## Material de Flutter (2026-12-11)

Home, router y ventas usan `package:flutter/material.dart`, compatible con las localizaciones y temas de `MaterialApp`; no mezclar con widgets de `material_ui`. Validación local con prueba de widget y hot reload; UAT de ventas pendiente.

## Permisos CRUD por Grupo Front (2026-12-19)

En Grupos (Front), Flutter carga la matriz completa mediante GET `/access/grupos-front/:id/permisos-crud` y guarda la configuración de un Front mediante PUT `/access/grupos-front/:id/permisos-crud-front`, enviando `expectedPermisos` como snapshot de concurrencia. La UI no pide elegir Backends: API usa el catálogo canónico Front→Backend, expande el cambio a todos sus módulos Backend y aplica a todos la unión máxima R/C/U/D existente y solicitada. `USR_MOD_SUC` continúa gobernando solo alcance de sucursales.

El editor explica por qué Guardar queda bloqueado cuando el Front no tiene mapa canónico o contiene relaciones Backend inactivas/ambiguas o grants obsoletos; esas relaciones se corrigen en el catálogo de API. Si los grants activos difieren, los flags permanecen visibles para restaurar la unión máxima y Guardar no permite quitar banderas necesarias antes de aplicar la misma configuración a todos los Backends.

El PUT legado `/access/grupos-front/:id/permisos-crud` sigue disponible solo para compatibilidad; exige snapshot completo y relaciones canónicas. No se hallaron escritores Flutter locales hacia ese PUT; consumidores externos no están inventariados. La integración del resolver CRUD en operaciones se hace por módulo, no implica habilitación automática global. Sin UAT ni despliegue.

## Auth y Usuarios — corte local (2026-12-13)

La UI conserva el contrato de cambio de contraseña y administración de usuarios. API redacta `currentPassword/newPassword` en la auditoría global; prueba unitaria y build pasaron, sin lectura de DB. No se modificó la UI. Alta/edición de usuarios Cajas conserva la sincronización comercial `PV_OPV`; API ya no encola sincronización biométrica desde estos formularios.

## CRUD Front y sucursal — Conteos/Inventarios (2026-12-18)

Inventarios consulta banderas por pareja Front `DAT_JAA_ALM` y Backend (`conteos`, `datcontctrl`, `datdetsvr`) y muestra acciones según R/C/U/D. Lista y formularios usan sucursales UMS; solo `accesoTotal` explícito permite elegir sucursales globalmente. Capturas conserva permisos y sucursales independientes `DAT_CONT_CAPTURA`/`capturas`. El detalle muestra sincronización solo con U en Conteos y R en Capturas. API rechaza igualmente cualquier petición no autorizada. Flutter 49/49 y Dart analyze sin incidencias después del gate final; Flutter web sirve en `127.0.0.1:64002`, con API local 3000. Vista autenticada y UAT aún pendientes.

## Preproducción: modificación masiva DAT_ART

La vista previa de cambios UPC consulta el catálogo y muestra conflictos antes de procesar. API y SQL compatibles activos en desarrollo; UAT pendiente. Ver `docs/modules/inventarios/README.md`.
