import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'deptos_api.dart';
import 'deptos_models.dart';
import '../access/access_models.dart';
import '../access/access_providers.dart';

const deptosCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DEPARTAMENTOS',
  backendCode: 'deptos',
);

final deptosCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  deptosCrudQuery,
);

final deptosApiProvider = Provider<DeptosApi>(
  (ref) => DeptosApi(ref.read(dioProvider)),
);

final deptosListProvider = FutureProvider.autoDispose<List<DeptoModel>>((
  ref,
) {
  return ref.watch(adminDeptosListProvider.future);
});

final adminDeptosListProvider = FutureProvider.autoDispose<List<DeptoModel>>((
  ref,
) async {
  final permission = await ref.watch(deptosCrudPermissionProvider.future);
  if (!permission.canRead) {
    throw StateError('Sin permiso de lectura para departamentos.');
  }
  return ref.read(deptosApiProvider).fetchAdminDeptos();
});

final adminDeptoProvider = FutureProvider.autoDispose.family<DeptoModel, int>((
  ref,
  id,
) async {
  final permission = await ref.watch(deptosCrudPermissionProvider.future);
  if (!permission.canRead) {
    throw StateError('Sin permiso de lectura para departamentos.');
  }
  return ref.read(deptosApiProvider).fetchAdminDepto(id);
});

final deptoProvider = FutureProvider.autoDispose.family<DeptoModel, int>((
  ref,
  id,
) {
  return ref.watch(adminDeptoProvider(id).future);
});
