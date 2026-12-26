import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/home/home_models.dart';
import 'package:ioe_app/features/home/home_page.dart';

void main() {
  const routes = <String, (String, String?)>{
    'SYS_DAT_MAE': ('Datos Maestros', '/masterdata'),
    'ADMIN_DAT_FORM': (
      'Administración de formas de pago',
      '/masterdata/dat-form-admin',
    ),
    'DAT_JAA_DESC': ('Panel de alta de códigos de descuento', '/promociones'),
    'DAT_JAA_PROMO': ('Panel promociones', '/promociones'),
    'PV_PROMOCIONES': ('Promociones', '/promociones'),
    'PV_PROMO_GES': ('Gestión de promociones', '/promociones'),
    'UNMAPPED_PROMO_PANEL': ('Panel de promociones', null),
    'DAT_SEG_FAC': ('Modulo de Seguimiento de Facturación', '/facturacion'),
    'CATALOGOS': ('Catálogos', null),
    'DAT_JAA_ETB': ('Control de pedido especial', null),
    'DAT_MA_PROV': ('Proveedores', null),
    'DAT_JAA_PROV': ('Alta de Proveedores', null),
    'DAT_JAA_TRAS': (
      'Traspasos entre almacenes',
      '/modulos/traspasos-almacenes',
    ),
    'DAT_JAA_VTAS': ('Ventas por Cliente', null),
    'DAT_JAO_CON': ('Consultas', null),
    'DAT_JAO_INSUMO': ('INSUMOS DE TALLER', '/modulos/taller/insumos'),
    'DAT_JAO_INSUMO_MAQUILADO': (
      'INSUMOS MAQUILADO',
      '/modulos/taller/insumos-maquilado',
    ),
    'DAT_JAO_INSUMO_BISELADO': (
      'INSUMOS BISELADO',
      '/modulos/taller/insumos-biselado',
    ),
  };

  for (final entry in routes.entries) {
    test('Ruta de Home para ${entry.key} con nombre DEV', () {
      final module = HomeModule(
        codigo: entry.key,
        nombre: entry.value.$1,
        depto: null,
        activo: true,
      );
      expect(module.homeRoute, entry.value.$2);
    });
  }
}
