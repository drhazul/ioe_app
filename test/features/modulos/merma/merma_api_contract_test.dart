import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/home/home_page.dart';
import 'package:ioe_app/features/modulos/merma/data/merma_api.dart';

void main() {
  late Dio dio;
  late _RecordingAdapter adapter;
  late MermaApi api;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'));
    adapter = _RecordingAdapter();
    dio.httpClientAdapter = adapter;
    api = MermaApi(dio);
  });

  tearDown(() => dio.close(force: true));

  test(
    'sucursal catalog scopes consulta and auditoria without default',
    () async {
      await api.catalogSucursales(vista: 'consulta');
      expect(adapter.lastRequest.path, '/mermas/catalogos/sucursales');
      expect(adapter.lastRequest.queryParameters, {'vista': 'consulta'});

      await api.catalogSucursales(vista: 'auditoria');
      expect(adapter.lastRequest.queryParameters, {'vista': 'auditoria'});

      await api.catalogSucursales();
      expect(adapter.lastRequest.queryParameters, isEmpty);
    },
  );

  test(
    'auditoria uses pending endpoint and preserves current filters',
    () async {
      await api.fetchAuditoriaPendientes(
        page: 2,
        limit: 25,
        docmer: '  12345  ',
        usuario: 'ana',
        suc: 'DF14',
        estatus: 'CONTABILIZADO',
        from: '2026-12-01',
        to: '2026-12-02',
      );

      expect(adapter.lastRequest.path, '/mermas/auditoria/pendientes');
      expect(adapter.lastRequest.queryParameters, {
        'page': 2,
        'limit': 25,
        'docmer': '12345',
        'usuario': 'ana',
        'suc': 'DF14',
        'estatus': 'CONTABILIZADO',
        'from': '2026-12-01',
        'to': '2026-12-02',
      });
    },
  );

  test('label view is optional and management sends gestion', () async {
    await api.etiqueta('12345');
    expect(adapter.lastRequest.path, '/mermas/consulta/12345/etiqueta');
    expect(adapter.lastRequest.queryParameters, isEmpty);

    await api.etiqueta('12345', vista: 'gestion');
    expect(adapter.lastRequest.queryParameters, {'vista': 'gestion'});
  });

  test('home maps actual merma module codes to their flows', () {
    expect(mermaHomeRouteForCode('DAT_JAA_MERM'), '/modulos/merma/gestion');
    expect(mermaHomeRouteForCode('DAT_CONSU_MERMA'), '/modulos/merma/consulta');
    expect(
      mermaHomeRouteForCode('DAT_AUDIT_MERMA'),
      '/modulos/merma/auditoria',
    );
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  RequestOptions get lastRequest => requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{"items":[],"total":0,"page":1,"limit":50}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
