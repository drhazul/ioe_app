import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/facturacion_routes.dart';
import 'package:ioe_app/features/home/home_models.dart';

void main() {
  const routes = {
    '/facturacion': 'FACTURA',
    '/facturacion-view': 'FACTURA_VIEW',
    '/facturacion/mtto-clientes': 'FACTURA_MTTOCLIENTE',
    '/facturacion/mtto-clientes-credito': 'GES_CRED',
    '/facturacion/pruebas': 'FACTURA_QUADRUM',
    '/facturacion/correo': 'FACTURA_QUADRUM',
    '/facturacion/csd': 'FACTURA_CSD',
    '/facturacion-sreqf': 'REG_SINREQF',
  };
  for (final route in routes.entries) {
    test('ruta independiente ${route.key}', () {
      for (final code in routes.values.toSet()) {
        for (final active in [true,false]) {
          final module = HomeModule(codigo: code, nombre: code, depto: null, activo: active);
          expect(hasFacturacionRouteAccess(route.key, [module]), active && code == route.value);
        }
      }
      expect(hasFacturacionRouteAccess(route.key, []), isFalse);
    });
  }
}
