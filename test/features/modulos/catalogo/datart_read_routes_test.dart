import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_api.dart';

void main() {
  test('catálogo usa lectura protegida y consumidores existentes conservan su ruta', () async {
    final paths = <String>[];
    final dio = Dio()..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      paths.add(options.path);
      handler.resolve(Response(requestOptions: options, data: <dynamic>[]));
    }));
    await DatArtApi(dio, catalogScope: true).fetchArticulos();
    await DatArtApi(dio, readFront: 'DAT_JAA_MB51').fetchArticulos();
    await DatArtApi(dio).fetchArticulos();
    expect(paths, ['/datart/gestion', '/datart/consulta/DAT_JAA_MB51', '/datart']);
  });

  test('previsualización envía archivo y conserva UPC como texto', () async {
    final dio = Dio()..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.path, '/datart/massive-preview');
      expect(options.method, 'POST');
      expect(options.data, isA<FormData>());
      handler.resolve(Response(requestOptions: options, data: {
        'rows': [
          {'renglon': 2, 'upcActual': '700001', 'upc': '0015100000', 'estado': 'CANDIDATO'},
        ],
      }));
    }));
    final result = await DatArtApi(dio).previewModificacionMasiva(
      bytes: [1, 2, 3], filename: 'prueba.xlsx',
    );
    expect(result.single['upc'], '0015100000');
    expect(result.single['upcActual'], '700001');
  });
}
