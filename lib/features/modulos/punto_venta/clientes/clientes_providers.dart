import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';

import 'clientes_api.dart';
import 'clientes_models.dart';

final clientesApiProvider = Provider<ClientesApi>((ref) => ClientesApi(ref.read(dioProvider)));

final clientesListProvider = FutureProvider.autoDispose<List<FactClientShpModel>>((ref) async {
  final api = ref.read(clientesApiProvider);
  return api.fetchClientes();
});

final clienteProvider = FutureProvider.autoDispose.family<FactClientShpModel, String>((ref, id) async {
  final api = ref.read(clientesApiProvider);
  return api.fetchCliente(id);
});

final pvClientesPermisosProvider = effectiveFrontCrudPermissionProvider(
  const EffectiveFrontCrudQuery(frontCode: 'PV_CAJAS', backendCode: 'factclientshp'),
);

final pvClientesSucursalesProvider = FutureProvider.autoDispose<List<SucursalModel>>((ref) async {
  final result = await ref.watch(dioProvider).get(
    '/factclientshp/sucursales-autorizadas',
    queryParameters: {'detalle': '1'},
  );
  return (result.data as List)
      .map((row) => SucursalModel.fromJson(Map<String, dynamic>.from(row as Map)))
      .toList();
});
