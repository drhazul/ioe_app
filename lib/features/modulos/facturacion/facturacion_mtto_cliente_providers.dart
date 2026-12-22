import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_providers.dart';

EffectiveFrontCrudQuery facturaClientesPermissionQuery(String vista) =>
    EffectiveFrontCrudQuery(
      frontCode: vista == 'credito' ? 'GES_CRED' : 'FACTURA_MTTOCLIENTE',
      backendCode: 'factclientshp',
    );

Future<void> _requireRead(Ref ref, String vista) async {
  final permission = await ref.watch(
    effectiveFrontCrudPermissionProvider(
      facturaClientesPermissionQuery(vista),
    ).future,
  );
  if (!permission.canRead) {
    throw StateError('Sin permiso de lectura para clientes.');
  }
}

class FacturaClientesFilter {
  const FacturaClientesFilter({this.suc, this.vista = 'mtto'});

  final String? suc;
  final String vista;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FacturaClientesFilter &&
        other.suc == suc &&
        other.vista == vista;
  }

  @override
  int get hashCode => Object.hash(suc, vista);
}

final facturaMttoAllowedSucursalesProvider = FutureProvider.autoDispose
    .family<List<String>, String>((ref, vista) async {
      await _requireRead(ref, vista);
      final api = ref.read(clientesApiProvider);
      return api.fetchAuthorizedSucursales(vista: vista);
    });

final facturaClientesProvider = FutureProvider.autoDispose
    .family<List<FactClientShpModel>, FacturaClientesFilter>((
      ref,
      filter,
    ) async {
      await _requireRead(ref, filter.vista);
      final api = ref.read(clientesApiProvider);
      final suc = filter.suc;
      return api.fetchClientes(suc: suc, vista: filter.vista);
    });
