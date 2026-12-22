import 'package:dio/dio.dart';

import 'clientes_models.dart';

class ClientesApi {
  final Dio dio;
  ClientesApi(this.dio);

  Map<String, dynamic>? _vistaParams(String? vista) =>
      vista == null ? null : {'vista': vista};

  Future<List<FactClientShpModel>> fetchClientes({
    String? suc,
    String? vista,
  }) async {
    final params = <String, dynamic>{
      '_': DateTime.now().millisecondsSinceEpoch,
      ...?_vistaParams(vista),
    };
    final sucTrimmed = suc?.trim().toUpperCase();
    if (sucTrimmed != null && sucTrimmed.isNotEmpty) {
      params['suc'] = sucTrimmed;
    }
    final res = await dio.get('/factclientshp', queryParameters: params);
    final list = (res.data as List<dynamic>)
        .map((e) => FactClientShpModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return list;
  }

  Future<FactClientShpModel> fetchCliente(String id, {String? vista}) async {
    final res = await dio.get(
      '/factclientshp/$id',
      queryParameters: {
        '_': DateTime.now().millisecondsSinceEpoch,
        ...?_vistaParams(vista),
      },
    );
    return FactClientShpModel.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<FactClientShpModel> createCliente(Map<String, dynamic> payload) async {
    final body = _clean(payload);
    final res = await dio.post('/factclientshp', data: body);
    return FactClientShpModel.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<FactClientShpModel> updateCliente(
    String id,
    Map<String, dynamic> payload, {
    String? vista,
  }) async {
    final body = _clean(payload);
    final res = await dio.patch(
      '/factclientshp/$id',
      data: body,
      queryParameters: {...?_vistaParams(vista)},
    );
    return FactClientShpModel.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Map<String, dynamic> _clean(Map<String, dynamic> payload) {
    return Map<String, dynamic>.from(payload);
  }

  Future<List<String>> fetchAuthorizedSucursales({String? vista}) async {
    final res = await dio.get(
      '/factclientshp/sucursales-autorizadas',
      queryParameters: {...?_vistaParams(vista)},
    );
    final data = res.data;
    if (data is List) {
      return data
          .map((e) => e?.toString() ?? '')
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList();
    }
    return [];
  }
}
