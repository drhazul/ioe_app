import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_controller.dart';
import '../../../../core/dio_provider.dart';
import '../../../masterdata/access/access_models.dart';
import '../../../masterdata/access/access_providers.dart';
import '../data/merma_api.dart';
import '../data/merma_repository.dart';
import '../domain/merma_models.dart';

class MermaGestionFilters {
  const MermaGestionFilters({
    this.page = 1,
    this.limit = 30,
    this.search,
    this.estatus,
    this.from,
    this.to,
  });

  final int page;
  final int limit;
  final String? search;
  final String? estatus;
  final String? from;
  final String? to;

  @override
  bool operator ==(Object other) {
    return other is MermaGestionFilters &&
        other.page == page &&
        other.limit == limit &&
        other.search == search &&
        other.estatus == estatus &&
        other.from == from &&
        other.to == to;
  }

  @override
  int get hashCode => Object.hash(page, limit, search, estatus, from, to);
}

final mermaApiProvider = Provider<MermaApi>((ref) {
  return MermaApi(ref.read(dioProvider));
});

const mermaGestionCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAA_MERM',
  backendCode: 'mermas',
);
const mermaConsultaCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_CONSU_MERMA',
  backendCode: 'mermas',
);
const mermaAuditoriaCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_AUDIT_MERMA',
  backendCode: 'mermas',
);
const mermaDatArtCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAA_MERM',
  backendCode: 'datart',
);

final mermaGestionCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  mermaGestionCrudQuery,
);
final mermaConsultaCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(mermaConsultaCrudQuery);
final mermaAuditoriaCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(mermaAuditoriaCrudQuery);
final mermaDatArtCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  mermaDatArtCrudQuery,
);

Future<EffectiveFrontCrudPermission> requireMermaAccess(
  Future<EffectiveFrontCrudPermission> permissionFuture, {
  bool canCreate = false,
  bool canUpdate = false,
  bool canDelete = false,
}) async {
  final permission = await permissionFuture;
  if (!permission.canRead ||
      (canCreate && !permission.canCreate) ||
      (canUpdate && !permission.canUpdate) ||
      (canDelete && !permission.canDelete)) {
    throw StateError('No tienes permiso para esta operación de mermas.');
  }
  return permission;
}

Future<T> runMermaCrudOperation<T>(
  Future<EffectiveFrontCrudPermission> permissionFuture,
  Future<T> Function() operation, {
  bool canCreate = false,
  bool canUpdate = false,
  bool canDelete = false,
}) async {
  await requireMermaAccess(
    permissionFuture,
    canCreate: canCreate,
    canUpdate: canUpdate,
    canDelete: canDelete,
  );
  return operation();
}

final mermaRepositoryProvider = Provider<MermaRepository>((ref) {
  return MermaRepository(ref.read(mermaApiProvider));
});

final mermaGestionProvider = FutureProvider.autoDispose
    .family<MermaPagedResult<MermaDocModel>, MermaGestionFilters>((
      ref,
      filters,
    ) async {
      await requireMermaAccess(
        ref.watch(mermaGestionCrudPermissionProvider.future),
      );
      final repo = ref.read(mermaRepositoryProvider);
      return repo.fetchGestion(
        page: filters.page,
        limit: filters.limit,
        search: _toText(filters.search),
        estatus: _toText(filters.estatus),
        from: _toText(filters.from),
        to: _toText(filters.to),
      );
    });

final mermaGestionCabecerasProvider = FutureProvider.autoDispose
    .family<List<MermaGestionCabeceraModel>, String?>((ref, suc) async {
      await requireMermaAccess(
        ref.watch(mermaGestionCrudPermissionProvider.future),
      );
      final repo = ref.read(mermaRepositoryProvider);
      return repo.fetchGestionCabecerasAbiertas(suc: _toText(suc));
    });

final mermaDetalleProvider = FutureProvider.autoDispose
    .family<MermaDocModel, String>((ref, docmer) async {
      await requireMermaAccess(
        ref.watch(mermaGestionCrudPermissionProvider.future),
      );
      final api = ref.read(mermaApiProvider);
      return api.fetchMerma(docmer);
    });

final mermaDetalleConsultaProvider = FutureProvider.autoDispose
    .family<MermaDocModel, String>((ref, docmer) async {
      await requireMermaAccess(
        ref.watch(mermaConsultaCrudPermissionProvider.future),
      );
      final api = ref.read(mermaApiProvider);
      return api.fetchMerma(docmer, consulta: true);
    });

class MermaContexto {
  const MermaContexto({
    required this.roleName,
    required this.isAdmin,
    required this.isInventoryRole,
  });
  final String roleName;
  final bool isAdmin;
  final bool isInventoryRole;
}

final mermaContextoProvider = FutureProvider.autoDispose<MermaContexto>((
  ref,
) async {
  final auth = ref.watch(authControllerProvider);
  final roleId = auth.roleId;
  if (!auth.isAuthenticated || roleId == null || roleId < 0) {
    throw StateError('Identidad inválida');
  }

  final dio = ref.read(dioProvider);
  final res = await dio.get('/mermas/gestion/contexto');
  final payload = res.data;
  if (payload is! Map ||
      payload['roleName'] is! String ||
      payload['isAdmin'] is! bool ||
      payload['isInventoryRole'] is! bool) {
    throw StateError('Contexto de merma inválido');
  }
  return MermaContexto(
    roleName: (payload['roleName'] as String).trim().toUpperCase(),
    isAdmin: payload['isAdmin'] as bool,
    isInventoryRole: payload['isInventoryRole'] as bool,
  );
});

String? _toText(dynamic value) {
  final text = (value ?? '').toString().trim();
  return text.isEmpty ? null : text;
}
