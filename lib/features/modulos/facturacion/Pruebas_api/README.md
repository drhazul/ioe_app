# Pantallas Quadrum

Reintento de correo valida ID entero o textual BIGINT dentro del handler;
no convertir directamente con `as num` en el botón. API entrega entero seguro.
Esta acción encola correo con XML/PDF existentes y conserva UUID del CFDI.

Esta carpeta contiene pantallas y clientes Flutter del flujo Quadrum; `facturacion_page.dart` de Facturify permanece separado.

## Permisos CRUD

- Las pantallas consultan `FACTURA_QUADRUM` / `cfdi` mediante `effectiveFrontCrudPermissionProvider`. R habilita consulta y simulaciones; emitir facturas, notas y complementos exige R+C; cancelar exige R+U.
- El panel de correo consulta `FACTURA_QUADRUM` / `cfdi_correo`. R permite configuración e historial de solo lectura; guardar configuración, OAuth, prueba y reintento exigen R+U.
- El RFC emisor y su CSD/cuenta identifican la operación fiscal. No derivar timbrado ni certificados de sucursal; permisos CRUD no cambian ese alcance.
- API conserva autorización final en cada endpoint. Estos controles de Flutter no sustituyen los guards del servidor.

## Panel de correo

- `cfdi_correo_page.dart`: configuración, conexión Gmail OAuth, prueba de envío e historial de outbox en `/facturacion/correo`.
- `cfdi_correo_api.dart` consume `/cfdi/correo/*`; proveedores Riverpod viven en `cfdi_correo_providers.dart`.
- `correo_oauth_launcher*.dart` abre una pestaña desde el gesto del usuario y usa enlace copiable si el navegador bloquea la ventana.
- La ruta y botón Correo usan CRUD `FACTURA_QUADRUM` / `cfdi_correo`: R permite configuración e historial; guardar, OAuth, prueba y reintento necesitan R+U. El rol 8002 no concede acceso por sí solo; API valida las banderas efectivas. El callback OAuth público conserva validación de state.
- El refresh token nunca vive en Flutter; callback backend lo cifra y persiste. No guardar secretos OAuth en código, assets o `.env` de la App.
- El panel necesita API activa, DDL aplicado, variables seguras y cuenta autorizada. Su existencia en código no implica servicio desplegado.


## Consulta SAT Quadrum (2026-10-13)

Corrección exclusiva de API: obtiene_status_sat selecciona nombres de credenciales según WSDL de producción/desarrollo. Contrato HTTP Flutter y UI sin cambios. Código local validado; despliegue y consulta real pendientes. Seguimiento canónico en ioe-api/docs/modules/cfdi/QUADRUM_POST_TIMBRADO_CORRECCION_SEGUIMIENTO.md.


## Quadrum sin límite de sucursal (2026-10-14)

Excepción autorizada por titular: operación documental de API Quadrum deja de limitar por sucursal; valida RFC emisor del documento y cuenta/CSD propios. JWT y permisos administrativos permanecen. Sin cambios de contrato HTTP ni Dart; selección de sucursal en listado es filtro comercial. Acta canónica en ioe-api/docs/modules/cfdi/QUADRUM_DF06_VF0007_20261014.md.


## Cancelación Quadrum sin bloqueo de habilitación (2026-10-29)

API incorpora localmente validación de cancelación independiente de listas RFC/flujo y bandera de emisión. Flutter conserva confirmación de operación y contrato HTTP; no se modifica Dart para resolver este bloqueo interno. Referencia canónica: ioe-api/docs/modules/cfdi/QUADRUM_CANCELACION_SEGUIMIENTO_20261029.md. Despliegue conjunto y UAT fiscal pendientes; no interpretar pruebas offline como cancelación efectiva. Notas de soporte descartadas por titular.
