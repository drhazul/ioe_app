# Plan de integración de Insumos desde modificaciones-pablo

## Estado

Integración técnica local completada; queda solo UAT físico del titular. API, Flutter y permisos DEV están implementados y revisados. No hubo cambios a producción, commits ni publicación.

## Fuente y alcance

| Repositorio | `HEAD` local base | Fuente `origin/modificaciones-pablo` integrada selectivamente |
|---|---|---|
| `ioe_app` | `6b4b765eb5cace6bb9c93735edd7c817b509a43a` | `f4c95907ecc22c723dbb973e5e6ce02520ad0341` |
| `ioe-api` | `0152ad068c7c3bce3e6af91c47f9f3cb185c3d24` | `c30984949e40e1c337b29bdd5800d56c2116bca6` |

No se hizo merge, checkout ni cherry-pick. Se trajeron solo Insumos y cambios mínimos necesarios en lectores compartidos y transferencia a T001. Se preservaron cambios locales preexistentes. Cambios ajenos presentes en la rama Pablo quedaron fuera.

## Diseño integrado

- Tres Front: `DAT_JAO_INSUMO`, `DAT_JAO_INSUMO_MAQUILADO`, `DAT_JAO_INSUMO_BISELADO`.
- Backend principal de los tres: `traspasos-almacenes` (DEV `IDMODULO=2041`).
- La UI obtiene permisos CRUD efectivos por Front/grupo. API exige R para consultas y C para la descarga que descuenta insumos y escribe historial. U/D no se concede ni se usa en Insumos.
- Lecturas auxiliares consumen `datart`, `datmb52`, `jrq` y colaboradores de Taller bajo el Front Insumos efectivo; quedan en lectura. Las escrituras del flujo de traspasos siguen protegidas por `DAT_JAA_TRAS` y su Backend. No se deriva permiso de un endpoint compartido.
- Acceso por sucursal lo resuelve `AccessService` para el Front efectivo; sin filas UMS se conserva sucursal primaria válida del usuario. No se añaden IDs de colaborador ni sucursales permitidas en código.
- La selección de receptor para T001 usa personal activo de Taller/Biselado de la sucursal destino real. API vuelve a validar ID, departamento, estatus y sucursal en la transición; no confía en el filtro visual.
- Al completar traspaso a T001, API descuenta/actualiza inventario en la transacción existente y crea historial para artículos incluidos de clases de insumo 30201/30202. La clave DOC+IDPD y comprobación previa evitan duplicados.

## Fases y resultado

1. **Rama completa y referencias — completado.** Se inspeccionaron commits, pantallas, API, rutas y SQL. Se fijaron los SHAs de arriba; no se importaron cambios ajenos.
2. **Contratos y consumidores — completado.** Se integraron rutas Flutter, Home/router, APIs de historia/descarga, filtros y lectores. El selector de receptor usa la sucursal destino y lista bajo R de `DAT_JAA_TRAS`.
3. **CRUD y sucursales — completado.** Catálogo canónico Front→Backend contiene las tres relaciones. API valida permisos y alcance de cada Front; la UI solo habilita acciones permitidas. Los tres grants DEV están inventariados y tienen rollback.
4. **BD desarrollo — completado.** Identidad verificada como `IOEDESARROLLO` en `dd7842d7ba7e`. `INSUMO_HIST`, tablas de traspaso, catálogos Front/Backend y enlaces de grupo ya existían y coincidían con los scripts de Pablo; no se ejecutó DDL ni se modificaron datos funcionales. Solo se insertaron tres filas CRUD transaccionales en `GRUPMOD_FRONT_PERM`.
5. **Integración selectiva — completado.** Se añadieron pantallas y código API de Insumos, scripts de esquema/grupos como migración idempotente, guardias, lecturas compartidas y registro de historia al completar T001. Las restricciones fijas heredadas de DF01/tres IDs se reemplazaron por sucursal destino y asignaciones reales.
6. **Pruebas técnicas — completado.** Nest build; suite completa API 224/224 suites y 1.671/1.671 pruebas; Flutter analyze, 245/245 pruebas de módulos y build web. Pruebas focales cubren lectores, sucursal destino, receptor no codificado, límites reales de longitud, historial T001 idempotente y no inserción para otros almacenes.
7. **UAT físico — pendiente del titular.** Es el único gate restante. Probar usuarios de cada grupo en sucursal propia/asignada y no asignada; revisar consulta y descarga; completar un traspaso T001 y confirmar receptor, stock e historial; comprobar que otros almacenes conservan su flujo.

## BD, recuperación y operación

Detalle de esquema, constraints, índices, grants, evidencia y recuperación: [`INVENTARIO_BD_INSUMOS_PABLO_20261223.md`](../../ioe-api/docs/modules/inventarios/INVENTARIO_BD_INSUMOS_PABLO_20261223.md).

Scripts de esquema/grupos de Pablo solo se ejecutan si preflight confirma objetos faltantes y destino DEV autorizado. Grants usan el script guardado por identidad de servidor/BD. Rollback borra únicamente las tres filas si aún coinciden exactamente; nunca borra tablas ni historial. Producción requiere autorización explícita y no forma parte de este plan.
