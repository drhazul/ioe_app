import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import '../access/access_providers.dart';
import 'access_reg_suc_api.dart';
import 'access_reg_suc_models.dart';

void invalidateBranchAssignments(ProviderContainer container) {
  container.invalidate(accessRegSucListProvider);
  container.invalidate(accessRegSucProvider);
  // Los catálogos y resultados con alcance observan el permiso efectivo.
  container.invalidate(effectiveFrontCrudPermissionProvider);
}

final accessRegSucApiProvider = Provider<AccessRegSucApi>(
  (ref) => AccessRegSucApi(ref.read(dioProvider)),
);

final accessRegSucListProvider = FutureProvider.autoDispose
    .family<List<AccessRegSucModel>, AccessRegSucFilters>((ref, filters) async {
      final api = ref.read(accessRegSucApiProvider);
      return api.fetchAll(sucUsuario: filters.sucUsuario, depto: filters.depto);
    });

final accessRegSucProvider = FutureProvider.autoDispose
    .family<AccessRegSucModel, AccessRegSucKey>((ref, key) async {
      final api = ref.read(accessRegSucApiProvider);
      return api.fetchOne(key.modulo, key.usuario, key.suc);
    });
