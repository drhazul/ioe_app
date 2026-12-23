import 'package:dio/dio.dart';

import 'insumo_historial_models.dart';

class InsumoHistorialApi {
  InsumoHistorialApi(this._dio);

  final Dio _dio;

  Future<InsumoHistorialResult> fetchHistory({
    required String sucursal,
    String colaborador = '',
    String articulo = '',
    String desde = '',
    String hasta = '',
    int page = 1,
    int limit = 200,
  }) async {
    final response = await _dio.get(
      '/traspasos-almacenes/insumos-historial',
      queryParameters: {
        'suc': sucursal,
        'colaborador': colaborador,
        'articulo': articulo,
        'desde': desde,
        'hasta': hasta,
        'page': page,
        'limit': limit,
      },
    );
    return InsumoHistorialResult.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<Map<String, double>> fetchSummary(String sucursal) async {
    final response = await _dio.get(
      '/traspasos-almacenes/insumos-historial/resumen',
      queryParameters: {'suc': sucursal},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    final rows = data['items'];
    if (rows is! List) return const {};
    return {
      for (final value in rows.whereType<Map>())
        '${value['ART'] ?? value['art'] ?? ''}'.trim(): _number(
          value['CTDA'] ?? value['ctda'],
        ),
    };
  }

  Future<List<InsumoHistorialCollaborator>> fetchCollaborators({
    required String sucursal,
    String articulo = '',
    String desde = '',
    String hasta = '',
  }) async {
    final response = await _dio.get(
      '/traspasos-almacenes/insumos-historial/colaboradores',
      queryParameters: {
        'suc': sucursal,
        'articulo': articulo,
        'desde': desde,
        'hasta': hasta,
      },
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    final rows = data['items'];
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map(
          (row) => InsumoHistorialCollaborator.fromJson(
            Map<String, dynamic>.from(row),
          ),
        )
        .where((item) => item.id.isNotEmpty && item.name.isNotEmpty)
        .toList(growable: false);
  }
}

double _number(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse((value ?? '').toString()) ?? 0;
