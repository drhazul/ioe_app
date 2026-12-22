import 'package:dio/dio.dart';

import 'deptos_models.dart';

class DeptosApi {
  final Dio dio;
  DeptosApi(this.dio);

  Future<List<DeptoModel>> fetchDeptos({String? nombre, bool? activo}) async {
    final query = <String, dynamic>{};
    if (nombre != null && nombre.isNotEmpty) query['nombre'] = nombre;
    if (activo != null) query['activo'] = activo.toString();

    final res = await dio.get(
      '/deptos/admin',
      queryParameters: query.isEmpty ? null : query,
    );
    final list = (res.data as List<dynamic>)
        .map((e) => DeptoModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return list;
  }

  Future<DeptoModel> fetchDepto(int id) async {
    final res = await dio.get('/deptos/admin/$id');
    return DeptoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<DeptoModel> createDepto(Map<String, dynamic> payload) async {
    final body = _clean(payload);
    final res = await dio.post('/deptos', data: body);
    return DeptoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<DeptoModel> updateDepto(int id, Map<String, dynamic> payload) async {
    final body = _clean(payload);
    final res = await dio.patch('/deptos/$id', data: body);
    return DeptoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> deleteDepto(int id) async {
    await dio.delete('/deptos/$id');
  }

  /// Endpoints canónicos de lista y detalle, incluidos por selectores con R.
  Future<List<DeptoModel>> fetchAdminDeptos({
    String? nombre,
    bool? activo,
  }) async {
    final query = <String, dynamic>{};
    if (nombre != null && nombre.isNotEmpty) query['nombre'] = nombre;
    if (activo != null) query['activo'] = activo.toString();

    final res = await dio.get(
      '/deptos/admin',
      queryParameters: query.isEmpty ? null : query,
    );
    return (res.data as List<dynamic>)
        .map((e) => DeptoModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<DeptoModel> fetchAdminDepto(int id) async {
    final res = await dio.get('/deptos/admin/$id');
    return DeptoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<DeptoModel> createAdminDepto(Map<String, dynamic> payload) async {
    final res = await dio.post('/deptos/admin', data: _clean(payload));
    return DeptoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<DeptoModel> updateAdminDepto(
    int id,
    Map<String, dynamic> payload,
  ) async {
    final res = await dio.patch('/deptos/admin/$id', data: _clean(payload));
    return DeptoModel.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> deleteAdminDepto(int id) async {
    await dio.delete('/deptos/admin/$id');
  }

  Map<String, dynamic> _clean(Map<String, dynamic> payload) {
    return Map<String, dynamic>.from(payload);
  }
}
