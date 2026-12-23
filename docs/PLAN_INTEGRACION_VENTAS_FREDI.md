# Plan de integración: ventas desde modificaciones-fredi

## Alcance y evidencia inicial

- Destino: `Compilacion_preproduccion/ioe_app`, rama local `modificaciones_preproduccion` en `e081225` al preparar este plan.
- Origen GitHub consultado: `origin/modificaciones-fredi` en `d1448e11d36dbfe02a3a19341c7953926fac655c`; la referencia local coincide. Base común `7c8c8c01f5b9fc6ab4f4ffa6d19114ce44028639`.
- El historial del directorio de ventas contiene `94ba4f1`, `88eb01a` y `d1448e1`. La comparación desde base común muestra 15 archivos, pero no identifica por sí sola qué falta en destino: comparar también contra el contenido local actual, que ya contiene ventas y controles posteriores.
- Backend local contiene `VentasAccessGuard`, servicios de ventas y pruebas de alcance/exportación. Front y API tienen cambios locales ajenos sin confirmar; preservarlos íntegros.

## Integración ejecutada

1. Referencias remotas verificadas al cierre: Front `origin/modificaciones-fredi` = `d1448e11d36dbfe02a3a19341c7953926fac655c`; API = `84e4aa594ff4ebf3cadb18249ec623eff58133c7`. Base local previa a integrar: Front `e081225`, API `56b4318`. Resultado local: Front `474a55c`, API `0152ad0`, ambos en `modificaciones_preproduccion`.
2. El destino ya contenía el módulo Ventas y su control local CRUD. Se conservaron sus providers, rutas y autorización por Front/Backend; se incorporó el cambio funcional aplicable de análisis de riesgo: agrupación temporal y apertura del análisis individual desde la matriz. No se reemplazó el módulo completo de Fredi.
3. API: se integraron el detalle de ventas por cliente/producto y las hojas de resumen/detalle Excel. Pagos se agrupan por folio para no multiplicar las partidas; el conteo global usa folios distintos y los periodos del detalle siguen los ya normalizados por la matriz.
4. Seguridad: se conserva `AccessService` y el par `MOD_VENTAS`/`MOD_VENTAS`. El acceso total requiere asignación explícita; el servicio espera esa comprobación antes de decidir alcance. El alcance limitado sale de asignaciones activas de `USR_MOD_SUC` para `MOD_VENTAS`; se retiró del flujo integrado la concesión implícita por rol o por listas de sucursales.
5. Para consultas amplias, las uniones por `IDFOL` usan igualdad directa. En IOEDESARROLLO se verificaron claves sin espacios iniciales en las tablas consultadas e índices que comienzan por `IDFOL`; la comparación de dos años terminó y concilió. No se afirma un plan de ejecución concreto.
6. SQL/BD: no se agregó ni ejecutó DDL y no se dejó DML persistente. Las consultas de conciliación fueron de lectura; la prueba HTTP de edición terminó con rollback y postflight sin filas de prueba. No se requiere archivo de migración ni actualización de inventario de esquema para esta integración.
7. No se importó `scripts/start-dev-safe.ps1` de Fredi: es configuración de arranque, ajena al módulo Ventas. También se evitó copiar formato masivo de otros archivos del commit Front.
8. Validación técnica registrada en [SEGUIMIENTO_INTEGRACION_VENTAS_FREDI.md](SEGUIMIENTO_INTEGRACION_VENTAS_FREDI.md). Sin publicación ni cambios de producción.

## Criterio de cierre

Integración técnica y verificaciones locales completadas. El siguiente paso es UAT físico del titular; queda fuera de este cierre técnico. No publicar ni desplegar como parte de este plan.
