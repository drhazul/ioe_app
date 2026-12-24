import 'package:dio/dio.dart';

import '../../traspasos_almacenes/data/traspasos_almacenes_api.dart';
import 'insumo_historial_models.dart';

class InsumoHistorialApi {
  InsumoHistorialApi(
    this._dio, {
    required this.frontCode,
    required PermissionReader permissionReader,
  }) : _permissionReader = permissionReader;

  final Dio _dio;
  final String frontCode;
  final PermissionReader _permissionReader;

  Future<void> _requireRead() async {
    if (!(await _permissionReader()).canRead) {
      throw StateError('No tienes permiso para consultar insumos.');
    }
  }

  Future<void> _requireCreate() async {
    if (!(await _permissionReader()).canCreate) {
      throw StateError('No tienes permiso para descargar insumos.');
    }
  }

  Future<InsumoHistorialResult> fetchHistory({
    required String sucursal,
    String colaborador = '',
    String articulo = '',
    String desde = '',
    String hasta = '',
    int page = 1,
    int limit = 200,
  }) async {
    await _requireRead();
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
        'front': frontCode,
      },
    );
    return InsumoHistorialResult.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<Map<String, double>> fetchSummary(String sucursal) async {
    await _requireRead();
    final response = await _dio.get(
      '/traspasos-almacenes/insumos-historial/resumen',
      queryParameters: {'suc': sucursal, 'front': frontCode},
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
    await _requireRead();
    final response = await _dio.get(
      '/traspasos-almacenes/insumos-historial/colaboradores',
      queryParameters: {
        'suc': sucursal,
        'articulo': articulo,
        'desde': desde,
        'hasta': hasta,
        'front': frontCode,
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

  Future<List<String>> downloadWorkshopSupplies({
    required String sucursal,
    required String tipo,
    required List<Map<String, dynamic>> articulos,
  }) async {
    await _requireCreate();
    final response = await _dio.post(
      '/traspasos-almacenes/insumos-descargar',
      queryParameters: {'front': frontCode},
      data: {'sucursal': sucursal, 'tipo': tipo, 'articulos': articulos},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    final items = data['descargados'];
    return items is List ? items.map((value) => '$value').toList() : const [];
  }
}

double _number(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse((value ?? '').toString()) ?? 0;
