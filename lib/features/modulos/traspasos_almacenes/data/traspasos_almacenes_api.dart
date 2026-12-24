import 'package:dio/dio.dart';

import '../../../masterdata/access/access_models.dart';
import '../domain/traspaso_almacen_models.dart';

class TraspasosAlmacenesApi {
  TraspasosAlmacenesApi(
    this._dio, {
    required PermissionReader permissionReader,
    this.frontCode = 'DAT_JAA_TRAS',
  }) : _permissionReader = permissionReader;

  final Dio _dio;
  final PermissionReader _permissionReader;
  final String frontCode;

  Future<void> _require(
    bool Function(EffectiveFrontCrudPermission) allowed,
    String operation,
  ) async {
    if (!allowed(await _permissionReader())) {
      throw StateError('No tienes permiso para $operation en Traspasos.');
    }
  }

  Future<void> _requireRead() =>
      _require((permission) => permission.canRead, 'consultar');

  Future<void> _requireCreate() =>
      _require((permission) => permission.canCreate, 'crear');

  Future<void> _requireUpdate() =>
      _require((permission) => permission.canUpdate, 'actualizar');

  Future<void> _requireDelete() =>
      _require((permission) => permission.canDelete, 'eliminar');

  Future<TraspasoHistorialPageResult> fetchHistory({
    int page = 1,
    int limit = 100,
  }) async {
    await _requireRead();
    final response = await _dio.get(
      '/traspasos-almacenes/historial',
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = response.data;
    if (data is! Map) {
      return TraspasoHistorialPageResult(
        items: const [],
        total: 0,
        page: page,
        limit: limit,
      );
    }
    final map = Map<String, dynamic>.from(data);
    final rawItems = map['items'];
    return TraspasoHistorialPageResult(
      items: rawItems is List
          ? rawItems
                .map(
                  (row) => TraspasoHistorialItem.fromJson(
                    Map<String, dynamic>.from(row as Map),
                  ),
                )
                .toList()
          : const [],
      total: int.tryParse('${map['total']}') ?? 0,
      page: int.tryParse('${map['page']}') ?? page,
      limit: int.tryParse('${map['limit']}') ?? limit,
    );
  }

  Future<TraspasoAlmacenPageResult> fetch({
    required String tipo,
    required int page,
    required int limit,
    String? doc,
    String? usuario,
    String? estatus,
    String? fecha,
    String? sucursal,
  }) async {
    await _requireRead();
    final query = <String, dynamic>{
      'tipo': tipo,
      'page': page,
      'limit': limit,
      'front': frontCode,
    };
    for (final entry in {
      'doc': doc,
      'usuario': usuario,
      'estatus': estatus,
      'fecha': fecha,
      'sucursal': sucursal,
    }.entries) {
      if ((entry.value ?? '').trim().isNotEmpty) {
        query[entry.key] = entry.value!.trim();
      }
    }
    final response = await _dio.get(
      '/traspasos-almacenes',
      queryParameters: query,
    );
    final data = response.data;
    if (data is! Map) {
      return TraspasoAlmacenPageResult(
        items: const [],
        total: 0,
        page: page,
        limit: limit,
      );
    }
    final map = Map<String, dynamic>.from(data);
    final rawItems = map['items'];
    return TraspasoAlmacenPageResult(
      items: rawItems is List
          ? rawItems
                .map(
                  (row) => TraspasoAlmacen.fromJson(
                    Map<String, dynamic>.from(row as Map),
                  ),
                )
                .toList()
          : const [],
      total: int.tryParse('${map['total']}') ?? 0,
      page: int.tryParse('${map['page']}') ?? page,
      limit: int.tryParse('${map['limit']}') ?? limit,
    );
  }

  Future<TraspasoAlmacen> create({
    required String almacenSalida,
    required String almacenEntrada,
    required String sucursalSalida,
    required String sucursalEntrada,
    String? documentoFuente,
  }) async {
    await _requireCreate();
    final response = await _dio.post(
      '/traspasos-almacenes',
      data: {
        'almSal': almacenSalida,
        'almEnt': almacenEntrada,
        'sucSal': sucursalSalida,
        'sucEnt': sucursalEntrada,
        if ((documentoFuente ?? '').trim().isNotEmpty)
          'docFuente': documentoFuente!.trim(),
      },
    );
    return TraspasoAlmacen.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<List<TraspasoArticuloFuente>> fetchSourceArticles({
    required String documento,
    required String almacenSalida,
    required String almacenEntrada,
    required String sucursalSalida,
  }) async {
    await _requireRead();
    final response = await _dio.get(
      '/traspasos-almacenes/documentos-fuente',
      queryParameters: {
        'doc': documento.trim(),
        'almSal': almacenSalida,
        'almEnt': almacenEntrada,
        'sucSal': sucursalSalida,
      },
    );
    final data = response.data;
    if (data is! Map || data['articulos'] is! List) return const [];
    return (data['articulos'] as List)
        .map(
          (row) => TraspasoArticuloFuente.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Future<void> addArticles(
    String document,
    List<Map<String, dynamic>> articles,
  ) async {
    await _requireCreate();
    await _dio.post(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos',
      data: {'articulos': articles},
    );
  }

  Future<void> updateArticleQuantity(
    String document,
    int detailId,
    double quantity,
  ) async {
    await _requireUpdate();
    await _dio.patch(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos/$detailId',
      data: {'cantidad': quantity},
    );
  }

  Future<void> removeArticle(String document, int detailId) async {
    await _requireDelete();
    await _dio.delete(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos/$detailId',
    );
  }

  Future<TraspasoAlmacen> updateArticleSelection(
    String document, {
    required bool confirm,
    List<int> articleIds = const [],
  }) async {
    await _requireUpdate();
    final response = await _dio.patch(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos/seleccion',
      data: {'confirmar': confirm, if (confirm) 'articulos': articleIds},
    );
    return TraspasoAlmacen.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<TraspasoAlmacen> updateStatus(
    String document,
    String status, {
    String? usrR,
  }) async {
    await _requireUpdate();
    final response = await _dio.patch(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/estatus',
      data: {
        'estatus': status,
        if (usrR != null && usrR.trim().isNotEmpty) 'usrR': usrR.trim(),
      },
    );
    return TraspasoAlmacen.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<List<TraspasoAlmacenArticulo>> fetchArticles(
    String document, {
    Map<String, dynamic>? filters,
  }) async {
    await _requireRead();
    final query = <String, dynamic>{'front': frontCode, ...?filters};
    final response = await _dio.get(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos',
      queryParameters: query,
    );
    final data = response.data;
    if (data is! List) return const [];
    return data
        .map(
          (row) => TraspasoAlmacenArticulo.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Future<List<TraspasoAlmacenSucursal>> fetchSucursales() async {
    await _requireRead();
    final response = await _dio.get(
      '/traspasos-almacenes/catalogos/sucursales',
    );
    if (response.data is! List) {
      throw const FormatException(
        'Respuesta inválida del catálogo de sucursales para Traspasos.',
      );
    }
    return (response.data as List)
        .whereType<Map>()
        .map(
          (row) =>
              TraspasoAlmacenSucursal.fromJson(Map<String, dynamic>.from(row)),
        )
        .where((row) => row.suc.isNotEmpty)
        .toList(growable: false);
  }
}

typedef PermissionReader = Future<EffectiveFrontCrudPermission> Function();
