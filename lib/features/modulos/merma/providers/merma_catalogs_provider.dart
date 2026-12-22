import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/merma_models.dart';
import 'merma_provider.dart';

final mermaMotivosProvider =
    FutureProvider.autoDispose<List<MermaCatalogOptionModel>>((ref) async {
      // The API catalog guard accepts any authorized Merma view and has no Front selector.
      final api = ref.read(mermaApiProvider);
      return api.catalogMotivos();
    });

final mermaClasificacionesProvider =
    FutureProvider.autoDispose<List<MermaCatalogOptionModel>>((ref) async {
      final api = ref.read(mermaApiProvider);
      return api.catalogClasificaciones();
    });

final mermaEstatusProvider =
    FutureProvider.autoDispose<List<MermaCatalogOptionModel>>((ref) async {
      final api = ref.read(mermaApiProvider);
      return api.catalogEstatus();
    });

final mermaAreasProvider =
    FutureProvider.autoDispose<List<MermaCatalogOptionModel>>((ref) async {
      final api = ref.read(mermaApiProvider);
      return api.catalogAreas();
    });

final mermaSucursalesProvider = FutureProvider.autoDispose
    .family<List<String>, String?>((ref, vista) async {
      final permissionProvider = switch (vista?.trim().toLowerCase()) {
        'consulta' => mermaConsultaCrudPermissionProvider,
        'auditoria' => mermaAuditoriaCrudPermissionProvider,
        _ => mermaGestionCrudPermissionProvider,
      };
      await requireMermaAccess(ref.watch(permissionProvider.future));
      final api = ref.read(mermaApiProvider);
      return api.catalogSucursales(vista: vista);
    });

final mermaCatalogArticulosProvider = FutureProvider.autoDispose
    .family<MermaPagedResult<MermaArticuloModel>, Map<String, dynamic>>((
      ref,
      query,
    ) async {
      await requireMermaAccess(
        ref.watch(mermaGestionCrudPermissionProvider.future),
      );
      final api = ref.read(mermaApiProvider);
      return api.catalogArticulos(
        search: (query['search'] ?? '').toString().trim(),
        suc: (query['suc'] ?? '').toString().trim(),
        page: _toInt(query['page'], 1),
        limit: _toInt(query['limit'], 30),
      );
    });

int _toInt(dynamic value, int fallback) {
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}') ?? fallback;
}
