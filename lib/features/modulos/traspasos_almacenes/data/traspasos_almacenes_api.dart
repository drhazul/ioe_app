import 'package:dio/dio.dart';

import '../domain/traspaso_almacen_models.dart';

class TraspasosAlmacenesApi {
  TraspasosAlmacenesApi(this._dio);

  final Dio _dio;

  Future<TraspasoHistorialPageResult> fetchHistory({
    int page = 1,
    int limit = 100,
  }) async {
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
    final query = <String, dynamic>{'tipo': tipo, 'page': page, 'limit': limit};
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
    await _dio.patch(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos/$detailId',
      data: {'cantidad': quantity},
    );
  }

  Future<void> removeArticle(String document, int detailId) async {
    await _dio.delete(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos/$detailId',
    );
  }

  Future<TraspasoAlmacen> updateArticleSelection(
    String document, {
    required bool confirm,
    List<int> articleIds = const [],
  }) async {
    final response = await _dio.patch(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos/seleccion',
      data: {
        'confirmar': confirm,
        if (confirm) 'articulos': articleIds,
      },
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
    final response = await _dio.get(
      '/traspasos-almacenes/${Uri.encodeComponent(document)}/articulos',
      queryParameters: filters,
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
}
