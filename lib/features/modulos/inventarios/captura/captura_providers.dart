import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'captura_api.dart';
import 'captura_models.dart';

final capturaApiProvider = Provider<CapturaApi>(
  (ref) => CapturaApi(ref.read(dioProvider)),
);

const _capturasCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_CONT_CAPTURA',
  backendCode: 'capturas',
);

final conteosDisponiblesProvider =
    FutureProvider.autoDispose<List<ConteoDisponible>>((ref) async {
      final permissions = await ref.watch(
        effectiveFrontCrudPermissionProvider(_capturasCrudQuery).future,
      );
      if (!permissions.canRead) {
        throw StateError('No tienes permiso de lectura para capturas');
      }
      final api = ref.read(capturaApiProvider);
      return api.fetchConteosDisponibles();
    });

final capturaCorrectionUpcProvider = StateProvider<String?>((ref) => null);
final capturaSelectedContProvider = StateProvider<String?>((ref) => null);
final capturaSelectedAlmacenProvider = StateProvider<String?>((ref) => null);

String capturaKey(String cont, String suc) =>
    "${Uri.encodeComponent(cont)}|${Uri.encodeComponent(suc)}";
List<String> capturaParts(String key) =>
    key.split("|").map(Uri.decodeComponent).toList();

class CapturaListQuery {
  final String cont;
  final String suc;
  final String almacen;
  final String upc;
  final int page;
  final int limit;

  const CapturaListQuery({
    required this.cont,
    required this.suc,
    this.almacen = 'TODOS',
    this.upc = '',
    this.page = 1,
    this.limit = 50,
  });

  CapturaListQuery copyWith({
    String? cont,
    String? almacen,
    String? upc,
    int? page,
    int? limit,
  }) {
    return CapturaListQuery(
      cont: cont ?? this.cont,
      suc: suc,
      almacen: almacen ?? this.almacen,
      upc: upc ?? this.upc,
      page: page ?? this.page,
      limit: limit ?? this.limit,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CapturaListQuery &&
        other.cont == cont &&
        other.suc == suc &&
        other.almacen == almacen &&
        other.upc == upc &&
        other.page == page &&
        other.limit == limit;
  }

  @override
  int get hashCode => Object.hash(cont, suc, almacen, upc, page, limit);
}

final capturasListProvider = FutureProvider.autoDispose
    .family<CapturaListResponse, CapturaListQuery>((ref, query) async {
      final permissions = await ref.watch(
        effectiveFrontCrudPermissionProvider(_capturasCrudQuery).future,
      );
      if (!permissions.canRead) {
        throw StateError('No tienes permiso de lectura para capturas');
      }
      final api = ref.read(capturaApiProvider);
      return api.listarCapturas(
        cont: query.cont,
        suc: query.suc,
        almacen: query.almacen == 'TODOS' ? null : query.almacen,
        upc: query.upc.isEmpty ? null : query.upc,
        page: query.page,
        limit: query.limit,
      );
    });
