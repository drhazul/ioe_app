# Seguimiento — Insumos desde modificaciones-pablo

## Avance al 2026-12-23

**Integración técnica: 100%. Cierre global: 95%.** El 5% restante es UAT físico del titular, único pendiente. Código local sigue sin commit ni publicación.

## Integrado

- Rama Pablo verificada en Front `f4c95907ecc22c723dbb973e5e6ce02520ad0341` y API `c30984949e40e1c337b29bdd5800d56c2116bca6`; se integró por archivos/cambios selectivos. Sin merge, checkout, reset ni descarte de trabajo local. Cambios ajenos de esa rama quedaron fuera.
- Front: tres pantallas Insumos, Home/router, filtros, historial, descarga y permisos UI; dependencias existentes reutilizadas.
- API: mapa de Front→Backend, guardias CRUD, consultas e historial por Front, lectura contextual de artículos/MB52/JRQ/colaboradores, descarga transaccional y control de sucursal.
- Transferencias: listado y detalle muestran receptor. Para T001, selector y servidor usan colaborador activo de Taller/Biselado en la sucursal destino real; retiradas restricciones fijas DF01/IDs 6003, 6004 y 5017. La escritura continúa bajo `DAT_JAA_TRAS`.
- Completar T001 escribe `INSUMO_HIST` solo con artículos incluidos de clases 30201/30202, dentro de transacción, protegido por DOC+IDPD. Si valores superan longitudes comprobadas de BD, operación falla antes de actualizar stock.
- SQL de Pablo incorporado como migración idempotente y permiso DEV con rollback exacto. Detalle: [plan](PLAN_INTEGRACION_INSUMOS_PABLO.md) e [inventario BD](../../ioe-api/docs/modules/inventarios/INVENTARIO_BD_INSUMOS_PABLO_20261223.md).

## Base de datos desarrollo

- Destino confirmado: `172.16.100.40:1434 / IOEDESARROLLO`, servidor `dd7842d7ba7e`, ONLINE.
- `INSUMO_HIST`, traspasos, módulos y enlaces de grupo ya existían y coincidían con los scripts de Pablo; no se aplicó DDL ni se modificaron registros de inventario/historial.
- Se agregaron tres grants en una sola transacción: 7003→`DAT_JAO_INSUMO` R; 9004→`DAT_JAO_INSUMO_MAQUILADO` R+C; 9005→`DAT_JAO_INSUMO_BISELADO` R+C. U/D permanecen apagados. Ninguna fila UMS se creó; acceso continúa por asignaciones existentes o sucursal primaria válida.
- Postflight de solo lectura: [`insumos_db_inventory_readonly_dev_1798057852950.json`](../../ioe-api/outputs/insumos_db_inventory_readonly_dev_1798057852950.json). Aplicación y preimagen: [`apply_1798056607035.json`](../../ioe-api/outputs/insumos_crud_permissions_dev/apply_1798056607035.json). Reversa está en SQL guardado por identidad y flags exactos.

## Validación técnica

- API: `npm run build` correcto; **224 suites / 1.671 pruebas** correctas. Evidencia: [`insumos_api_tests_20261223.json`](../../ioe-api/outputs/insumos_api_tests_20261223.json). Focales de sucursal, receptor, historial y guardas: 7 suites / 90 pruebas antes del chequeo final; los dos specs afectados luego pasaron 22/22.
- Flutter: `flutter analyze` sin incidencias; `flutter test test/features/modulos` **245/245**; `flutter build web` terminó correctamente. El build reporta advertencias del dry-run Wasm en dependencia externa `image 4.3.0`; build web normal completó.
- Se ejecutó hot reload técnico en servidor Flutter local y se detuvo el proceso. No hubo cliente conectado, login, prueba visual ni llamadas a BD desde navegador.
- El inventario DEV se volvió a leer después de aplicar permisos; conteo mantiene 2 filas en `INSUMO_HIST` y 0 claves DOC/IDPD duplicadas.
- Producción no se consultó ni modificó. No se publicaron ramas ni commits.

## Único pendiente — UAT del titular

1. Entrar con usuarios de los grupos 7003, 9004 y 9005. Comprobar visibilidad R y C según matriz; confirmar que U/D no aparezcan.
2. Verificar descarga en sucursal propia/autorizada y rechazo al intentar una sucursal fuera de alcance.
3. En `DAT_JAA_TRAS`, liberar traspaso a T001 y confirmar solo colaboradores activos Taller/Biselado de la sucursal destino; completar documento de prueba y validar cantidades, receptor e historial.
4. Confirmar que otros destinos siguen completando flujo normal y no generan `INSUMO_HIST`.

Registrar folio de prueba y evidencia de pantalla/resultado. No usar producción. Solo después de tu UAT decidir siguiente paso; esta integración local no autoriza commit ni publicación.
