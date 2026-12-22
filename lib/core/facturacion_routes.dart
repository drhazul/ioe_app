import '../features/home/home_models.dart';

bool hasFacturacionRouteAccess(String location, List<HomeModule> modules) {
  final codes = modules.where((m) => m.activo).map((m) => m.codigo.trim().toUpperCase()).toSet();
  final path = location.split('/').where((part) => part.isNotEmpty).toList();
  if (path.isEmpty) return false;
  if (path.first == 'facturacion-view') return codes.contains('FACTURA_VIEW');
  if (path.first == 'facturacion-sreqf') return codes.contains('REG_SINREQF');
  if (path.first != 'facturacion') return false;
  final sub = path.length > 1 ? path[1] : '';
  return switch (sub) {
    'mtto-clientes-credito' => codes.contains('GES_CRED'),
    'mtto-clientes' => codes.contains('FACTURA_MTTOCLIENTE'),
    'csd' => codes.contains('FACTURA_CSD'),
    'correo' || 'pruebas' => codes.contains('FACTURA_QUADRUM'),
    _ => codes.contains('FACTURA'),
  };
}
