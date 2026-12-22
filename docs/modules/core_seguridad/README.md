# Core y seguridad (front)

Navega a otros README/AGENTS solo cuando la tarea lo requiera.

Enlaces relacionados:
- README principal del frontend: `README.md`
- AGENTS de este módulo: `docs/modules/core_seguridad/AGENTS.md`
- Otros módulos: `docs/modules/base_modulos/README.md`, `docs/modules/punto_venta/README.md`

## Conexion y entorno
- Variables de entorno:
- `API_BASE_URL`
- `API_BASE_URL_WEB`
- Resolucion de base URL (`lib/core/env.dart`):
- debug: `http://localhost:3000`.
- release web: `API_BASE_URL_WEB` y fallback `/api`.
- release mobile: `API_BASE_URL` y fallback hardcoded actual.
- En `main.dart`, el health check inicial consulta `/health`.

## Sesion, seguridad y navegacion
- `AuthController`:
- login con `/auth/login`.
- refresh proactivo y en demanda con `/auth/refresh`.
- timeout por inactividad (15 min) y registro de actividad por eventos de UI.
- Login web (2026-05-05): cuando una excepción llega minificada (`Instance of 'minified:...'`), la UI muestra fallback legible (`No se pudo iniciar sesión`) en lugar del texto minificado.
- `dio_provider`:
- agrega `Authorization` en requests protegidos.
- reintenta en 401 con refresh (si aplica).
- `router.dart` redirige segun `AuthState`.

## Reglas de autorizacion por sucursal (UI/API)
- Para modulos multi-sucursal, la UI debe respetar sucursales autorizadas por backend via `USR_MOD_SUC` y no forzar siempre `user.suc`.
- Modulos con regla activa:
- Inventarios (`DAT_JAA_ALM`).
- Control de cuentas (`DAT_CONS_CTAS`, `DAT_CTRL_CTAS`, `DAT_CTRL_CUENTAS`).
- Caja general (`DAT_FORM_ENTR_OPV`, `DAT_RES_ENTRE_CAJ`, `PV_ENTREGA_CG`).
- Si el usuario no-admin tiene sucursales vinculadas para el modulo, debe poder visualizar/procesar informacion de esas sucursales vinculadas.
- Compatibilidad legacy: si backend no encuentra filas activas en `USR_MOD_SUC` para el modulo, la app usa fallback a `user.suc`.
- La API es la fuente final de autorizacion; frontend solo refleja el contexto permitido y muestra error si backend rechaza.
- Acceso por sucursal (2026-05-06): en `/#/masterdata/access-reg-suc`, el filtro `Departamento` coincide por `departamento de usuario OR departamento de módulo front`; las opciones del combo salen de la unión de ambos catálogos.
- Caja general Excel: la hoja `DETALLE TRANSACCIONES` muestra `REQF` en la exportacion global y conserva el valor original (`-1/0/1`).
- Caja general Excel: los importes de `RESUMEN DIA` y `DETALLE TRANSACCIONES` se exportan como numericos con formato moneda (no texto).

## Regla principal FACTURA / FACTURA_VIEW (rutas y consultas)
- Toda nueva ruta, endpoint o consulta de facturación debe aplicar esta regla desde diseño.
- Enrutamiento UI:
- `/facturacion` requiere módulo front `FACTURA` (compatibilidad: `FACTURACION`, `PV_FACTURACION`, `FACT_IOE`).
- `/facturacion-view` requiere módulo front `FACTURA_VIEW`.
- Admin (rol/nivel administrativo configurado; incluye usuario `ADMIN`) mantiene bypass total en frontend y backend para consultar/editar/eliminar.
- Facturación no depende de `USR_MOD_SUC` en flujo base (`/facturacion`, `/facturacion-view`, unificación); no se requiere alta de admin en `USR_MOD_SUC` para habilitar estos accesos.
- El guardado fiscal desde validación usa `PATCH /facturacion/:idFol/cliente-fiscal` bajo gestión `FACTURA`; mantenimiento general continúa con alcance propio en `/factclientshp`.
- Excepción: `REG_SINREQF` sí depende de `USR_MOD_SUC` para alcance de sucursales en usuarios no-admin.
- En unificación de facturación (`/facturacion/unificaciones/*`), no se debe restringir gestión por `user.suc` del JWT cuando el usuario ya cuenta con permisos de gestión.



## Tiempo de espera de sesión — preproducción (2026-12-08)

Tiempo de espera de sesión integrado en fuente local de preproducción: administrador roleId 0 configura política Global; actividad y cierre coordinados con API. Requiere API y esquema compatibles; validación integrada y UAT pendientes.


## Ventas: acceso y validación local (2026-12-11)

Ventas: búsqueda de cliente disponible y porcentajes guardados se sincronizan al recibir proyección. Selectores consultan sucursales autorizadas de API sin reglas fijas por usuario; permisos de edición se reciben de API. Pruebas locales; UAT pendiente.


## Material de Flutter (2026-12-11)

Home, router y ventas usan `package:flutter/material.dart`, compatible con las localizaciones y temas de `MaterialApp`; no mezclar con widgets de `material_ui`. Validación local con prueba de widget y hot reload; UAT de ventas pendiente.

## Permisos CRUD por Grupo Front (2026-12-19)

La pantalla Grupos (Front) carga la matriz completa con GET `/access/grupos-front/:id/permisos-crud` y persiste cada Front por PUT `/access/grupos-front/:id/permisos-crud-front`, enviando `expectedPermisos` como snapshot. La UI selecciona Front; API calcula los Backends desde catálogo canónico y propaga a todos la unión máxima de `canRead`, `canCreate`, `canUpdate`, `canDelete` y `activo`. `USR_MOD_SUC` sigue separado como alcance de sucursales.

El PUT anterior por pares `/access/grupos-front/:id/permisos-crud` se conserva para compatibilidad: requiere snapshot completo, bloquea parejas no canónicas y revalida mapa/snapshot en transacción. No se encontraron escritores Flutter locales hacia esa ruta; clientes externos no están inventariados. La adopción del resolver para operaciones de cada módulo sigue siendo explícita y gradual. Análisis/tests técnicos y build no representan UAT ni despliegue.

## Cambio de contraseña y auditoría (2026-12-13)

La UI mantiene el contrato `POST /auth/change-password`. API filtra `currentPassword/newPassword` antes de escribir metadata de mutaciones en `AUDIT_LOG`; no hay cambio de formulario ni de payload. Prueba unitaria y build pasaron; persistencia DB no se verificó.

## Inventarios CRUD (2026-12-18)

Los permisos de lectura/operación se consultan por par Front/Backend; sucursales provienen de las asignaciones activas del módulo. Capturas usa `DAT_CONT_CAPTURA` por separado. No usar rol `1` ni sucursal `000` como bypass en estas pantallas. Restringir acciones en UI mejora el flujo, pero API aplica la autorización efectiva.
