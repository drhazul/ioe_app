import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import '../../../../core/dio_provider.dart';
import '../data/devolucion_proveedor_api.dart';
import '../domain/devolucion_proveedor_models.dart';

const devProvdCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DEV_PROVD',
  backendCode: 'devoluciones-proveedor',
);

final devProvdCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  devProvdCrudQuery,
);

Future<EffectiveFrontCrudPermission> requireDevProvdPermissions(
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
    throw StateError('No tienes permiso para esta operación de devoluciones.');
  }
  return permission;
}

final devolucionProveedorApiProvider = Provider(
  (ref) => DevolucionProveedorApi(ref.read(dioProvider)),
);
final devTypesProvider = FutureProvider.autoDispose<List<DevOption>>((
  ref,
) async {
  await requireDevProvdPermissions(
    ref.read(devProvdCrudPermissionProvider.future),
  );
  return ref.read(devolucionProveedorApiProvider).types();
});
final devReasonsProvider = FutureProvider.autoDispose<List<DevOption>>((
  ref,
) async {
  await requireDevProvdPermissions(
    ref.read(devProvdCrudPermissionProvider.future),
  );
  return ref.read(devolucionProveedorApiProvider).reasons();
});
final devProvidersProvider = FutureProvider.autoDispose<List<DevProvider>>((
  ref,
) async {
  await requireDevProvdPermissions(
    ref.read(devProvdCrudPermissionProvider.future),
  );
  return ref.read(devolucionProveedorApiProvider).providers();
});
final devBranchesProvider = FutureProvider.autoDispose<List<DevBranch>>((
  ref,
) async {
  await requireDevProvdPermissions(
    ref.read(devProvdCrudPermissionProvider.future),
  );
  return ref.read(devolucionProveedorApiProvider).branches();
});
final devDocumentProvider = FutureProvider.autoDispose
    .family<DevDocument, String>((ref, doc) async {
      await requireDevProvdPermissions(
        ref.read(devProvdCrudPermissionProvider.future),
      );
      return ref.read(devolucionProveedorApiProvider).fetchOne(doc);
    });

class DevFilters {
  const DevFilters({
    this.page = 1,
    this.document = '',
    this.suc = '',
    this.provider,
    this.status = '',
    this.date = '',
  });
  final int page;
  final String document;
  final String suc;
  final int? provider;
  final String status;
  final String date;
  @override
  bool operator ==(Object other) =>
      other is DevFilters &&
      other.page == page &&
      other.document == document &&
      other.suc == suc &&
      other.provider == provider &&
      other.status == status &&
      other.date == date;
  @override
  int get hashCode => Object.hash(page, document, suc, provider, status, date);
}

final devDocumentsProvider = FutureProvider.autoDispose
    .family<DevPaged<DevDocument>, DevFilters>((ref, f) async {
      await requireDevProvdPermissions(
        ref.read(devProvdCrudPermissionProvider.future),
      );
      return ref
          .read(devolucionProveedorApiProvider)
          .fetch(
            page: f.page,
            document: f.document,
            suc: f.suc,
            provider: f.provider,
            status: f.status,
            date: f.date,
          );
    });
