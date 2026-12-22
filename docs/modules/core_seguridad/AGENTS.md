# Core y seguridad (AGENTS front)

Navega a otros README/AGENTS solo cuando sea necesario.

Enlaces relacionados:
- AGENTS principal del frontend: `AGENTS.md`
- README de este módulo: `docs/modules/core_seguridad/README.md`
- Otros AGENTS: `docs/modules/base_modulos/AGENTS.md`, `docs/modules/punto_venta/AGENTS.md`

## Conexiones y consultas
- Base URL por `Env.apiBaseUrl`:
- debug: `http://localhost:3000`.
- release web: `API_BASE_URL_WEB` o fallback `/api`.
- release mobile: `API_BASE_URL` o fallback hardcoded actual.
- Login web (2026-05-05): ante errores minificados (`Instance of 'minified:...'`), presentar mensaje fallback legible y no exponer texto minificado al usuario final.
- `dio_provider` aplica:
- header `Authorization: Bearer`.
- refresh automatizado en 401 (excepto rutas auth).
- tracking de requests protegidos para idle timeout.
- Consultas del frontend siempre via APIs de feature (`*_api.dart`).

## Regla transversal UI/API: autorizacion por sucursal con USR_MOD_SUC
- En modulos multi-sucursal, la UI no debe asumir `user.suc` como unica sucursal operable para usuarios no-admin.
- Si backend expone sucursales autorizadas por `USR_MOD_SUC` para el modulo, la UI debe permitir consultar/procesar en todas esas sucursales vinculadas.
- El control de seguridad final siempre es backend; frontend solo habilita/oculta opciones segun contexto autorizado.
- Compatibilidad legacy: cuando backend no devuelve sucursales por `USR_MOD_SUC`, la UI puede operar con la sucursal del contexto (`user.suc`) para no romper flujos existentes.
- Acceso por sucursal (2026-05-06): en `/#/masterdata/access-reg-suc`, el filtro `Departamento` aplica coincidencia por `departamento de usuario OR departamento de módulo front`; el dropdown usa unión de departamentos.

## Regla principal FACTURA / FACTURA_VIEW (obligatoria)
- Esta regla es base para crear rutas, endpoints y consultas de facturación.
- Enrutamiento:
- `/facturacion` requiere módulo `FACTURA` (compat: `FACTURACION`, `PV_FACTURACION`, `FACT_IOE`).
- `/facturacion-view` requiere módulo `FACTURA_VIEW`.
- Admin (rol/nivel administrativo configurado; incluye usuario `ADMIN`) tiene bypass total en front y back para consultar/editar/eliminar en facturación.
- Facturación no usa `USR_MOD_SUC` como control de autorización en flujo base (`/facturacion`, `/facturacion-view`, unificación); no se requiere registro de admin en `USR_MOD_SUC`.
- La edición fiscal desde validación usa `PATCH /facturacion/:idFol/cliente-fiscal` y sigue permiso de gestión `FACTURA`; no debe volver a `PATCH /factclientshp/:id`, cuyo alcance corresponde a mantenimiento.
- Excepción: `REG_SINREQF` sí usa `USR_MOD_SUC` para alcance de sucursales no-admin.
- En unificación de facturación (`/facturacion/unificaciones/*`), no se debe forzar restricción operativa por `user.suc` del JWT cuando ya existe permiso de gestión.

## Caja General: autorizacion por sucursal
- Para `caja-general`, considerar autorizadas las sucursales vinculadas al usuario en `USR_MOD_SUC` para modulos `DAT_FORM_ENTR_OPV`, `DAT_RES_ENTRE_CAJ` y `PV_ENTREGA_CG`.
- No bloquear visualizacion/proceso por comparar exclusivamente contra `user.suc`; la UI debe respetar la sucursal seleccionada cuando backend la autoriza.
- Mantener manejo de error cuando backend rechace una sucursal fuera de la interseccion autorizada.
- Exportacion Excel global: la hoja `DETALLE TRANSACCIONES` incluye la columna `REQF` (dato entregado por backend desde `PV_CTR_FOL_ASVR.REQF`) y muestra el valor original (`-1/0/1`), sin convertirlo a booleano.
- Exportacion Excel global: los importes de `RESUMEN DIA` y `DETALLE TRANSACCIONES` deben escribirse como valores numericos y con formato moneda en Excel (no como texto).



## Tiempo de espera de sesión — preproducción (2026-12-08)

Tiempo de espera de sesión integrado en fuente local de preproducción: administrador roleId 0 configura política Global; actividad y cierre coordinados con API. Requiere API y esquema compatibles; validación integrada y UAT pendientes.


## Ventas: acceso y validación local (2026-12-11)

Ventas: búsqueda de cliente disponible y porcentajes guardados se sincronizan al recibir proyección. Selectores consultan sucursales autorizadas de API sin reglas fijas por usuario; permisos de edición se reciben de API. Pruebas locales; UAT pendiente.


## Material de Flutter (2026-12-11)

Home, router y ventas usan `package:flutter/material.dart`, compatible con las localizaciones y temas de `MaterialApp`; no mezclar con widgets de `material_ui`. Validación local con prueba de widget y hot reload; UAT de ventas pendiente.

## Reglas de permisos CRUD por Grupo Front

- Configurar derechos por par único `(idModFront, idModulo)` en la pantalla Grupos (Front), solo para módulos Front asignados al grupo.
- Cada par nuevo debe iniciar con `activo=false` y R/C/U/D falsos. El frontend envía `expectedPermisos` al guardar para que API pueda validar concurrencia.
- No usar `USR_MOD_SUC` como permiso CRUD; sigue siendo alcance de sucursal.
- No reintroducir pantalla/ruta/callers Flutter mutables de `Permisos por Rol (Backend)` sin nueva solicitud. Mantener disponibles catálogos Backend.
- Contrato frontend: GET `/access/grupos-front/:id/permisos-crud` carga matriz/snapshot; PUT `/access/grupos-front/:id/permisos-crud-front` configura solo el Front y deja que API aplique unión de banderas a todos sus Backend. PUT legacy sin sufijo queda en API por compatibilidad; no agregar caller Flutter mientras clientes externos no estén inventariados.

## Cambio de contraseña y auditoría (2026-12-13)

- Mantener el DTO actual de `POST /auth/change-password`; la redacción de campos sensibles ocurre en `AuditInterceptor` backend, incluida `currentPassword/newPassword` sin distinguir mayúsculas.
- No enviar passwords a logs propios ni cambiar el contrato Flutter para resolver un problema de auditoría backend. Mantener prueba unitaria; verificar DB antes de UAT.

## Front/Backend CRUD y sucursal (2026-12-18)
- Cada acción debe consultar la bandera del módulo Backend exacto enlazado al Front; `USR_MOD_SUC` aporta alcance de sucursal, no permiso CRUD.
- Para Conteos, controlar por separado `conteos`, `datcontctrl` y `datdetsvr`. Para sincronizar Capturas exigir además R de `DAT_CONT_CAPTURA`/`capturas`.
- Renderizar sucursales asignadas por módulo; acceso global requiere señal explícita `accesoTotal`. No inferir bypass por rol o código `000`.
