import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'sucursales_api.dart';
import 'sucursales_models.dart';
import '../access/access_models.dart';
import '../access/access_providers.dart';

const sucursalesCrudQuery = EffectiveFrontCrudQuery(frontCode: 'SUCURSALES', backendCode: 'dat-suc');
final sucursalesCrudPermissionProvider = effectiveFrontCrudPermissionProvider(sucursalesCrudQuery);
const sucursalesGestionCrudQuery = EffectiveFrontCrudQuery(frontCode: 'SUCURSALES', backendCode: 'sucursales');
final sucursalesGestionCrudPermissionProvider = effectiveFrontCrudPermissionProvider(sucursalesGestionCrudQuery);

final sucursalesApiProvider = Provider<SucursalesApi>(
  (ref) => SucursalesApi(ref.read(dioProvider), ref.read(storageProvider)),
);

final sucursalesListProvider = FutureProvider.autoDispose<List<SucursalModel>>((
  ref,
) async {
  final api = ref.read(sucursalesApiProvider);
  return api.fetchSucursales();
});

final sucursalesForFrontProvider = FutureProvider.autoDispose
    .family<List<SucursalModel>, String>((ref, frontCode) async {
      final api = ref.read(sucursalesApiProvider);
      return api.fetchSucursalesForFront(frontCode);
    });

final sucursalProvider = FutureProvider.autoDispose
    .family<SucursalModel, String>((ref, suc) async {
      final api = ref.read(sucursalesApiProvider);
      return api.fetchSucursal(suc);
    });

final sucursalesGestionListProvider =
    FutureProvider.autoDispose<List<SucursalGestionModel>>((ref) async {
      final permission = await ref.watch(sucursalesGestionCrudPermissionProvider.future);
      if (!permission.canRead) throw StateError('Sin permiso de lectura para sucursales.');
      final api = ref.read(sucursalesApiProvider);
      return api.fetchGestionSucursales();
    });
