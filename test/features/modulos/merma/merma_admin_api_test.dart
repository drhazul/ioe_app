import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/home/home_api.dart';

void main() {
  for (final scenario in <String, Map<String, dynamic>>{
    'true': {'isAdmin': true},
    'false': {'isAdmin': false},
    'ausente': {},
  }.entries) {
    test('menú API expone capacidad admin ${scenario.key}', () async {
      final adapter = _MenuAdapter(scenario.value);
      final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'))
        ..httpClientAdapter = adapter;
      addTearDown(() => dio.close(force: true));

      final menu = await HomeApi(dio).fetchHomeModules();

      expect(adapter.path, '/access/me/front-menu');
      expect(menu.isAdmin, scenario.key == 'true');
      expect(menu.modulos.single.codigo, 'DAT_JAA_MERM');
    });
  }
}

class _MenuAdapter implements HttpClientAdapter {
  _MenuAdapter(this.fields);
  final Map<String, dynamic> fields;
  String? path;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    path = options.path;
    return ResponseBody.fromString(
      jsonEncode({
        ...fields,
        'data': [
          {'codigo': 'DAT_JAA_MERM', 'nombre': 'Mermas', 'depto': null},
        ],
      }),
      200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}
