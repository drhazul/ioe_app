import 'package:dio/dio.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';

class TraspasosJrqApi {
  const TraspasosJrqApi(this._dio);

  final Dio _dio;

  Future<List<JrqDepaModel>> fetchDepa() =>
      _fetchAll('JRQ_DEPA', JrqDepaModel.fromJson);

  Future<List<JrqSubdModel>> fetchSubd({double? depa}) =>
      _fetchAll('JRQ_SUBD', JrqSubdModel.fromJson, parent: depa);

  Future<List<JrqClasModel>> fetchClas({double? subd}) =>
      _fetchAll('JRQ_CLAS', JrqClasModel.fromJson, parent: subd);

  Future<List<JrqSclaModel>> fetchScla({double? clas}) =>
      _fetchAll('JRQ_SCLA', JrqSclaModel.fromJson, parent: clas);

  Future<List<JrqScla2Model>> fetchScla2({double? scla}) =>
      _fetchAll('JRQ_SCLA2', JrqScla2Model.fromJson, parent: scla);

  Future<List<T>> _fetchAll<T>(
    String table,
    T Function(Map<String, dynamic>) decode, {
    double? parent,
  }) async {
    const pageSize = 50;
    final items = <T>[];
    var page = 1;
    while (page <= 200) {
      final query = <String, dynamic>{'front': 'DAT_JAA_TRAS', 'page': page};
      if (parent != null) query['parent'] = parent;
      final response = await _dio.get('/jrq/$table', queryParameters: query);
      final data = response.data;
      if (data is! Map || data['items'] is! List) {
        throw const FormatException('Respuesta inválida del catálogo JRQ.');
      }
      final raw = data['items'] as List;
      items.addAll(
        raw.whereType<Map>().map(
          (row) => decode(Map<String, dynamic>.from(row)),
        ),
      );
      final total = int.tryParse((data['total'] ?? '').toString());
      final reportedPageSize =
          int.tryParse((data['pageSize'] ?? '').toString()) ?? pageSize;
      if (raw.isEmpty ||
          (total != null && page * reportedPageSize >= total) ||
          raw.length < reportedPageSize) {
        break;
      }
      page++;
    }
    return items;
  }
}
