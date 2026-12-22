import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/datart_api.dart';

void main() {
  test('cotizaciones usa Front de caja también en reintento de compatibilidad', () async {
    final requests = <RequestOptions>[];
    final dio = Dio()..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      requests.add(options);
      handler.resolve(Response(requestOptions: options, data: <dynamic>[]));
    }));
    await DatArtApi(dio).fetchArticulos(suc: 'df01', art: 'ABC');
    expect(requests.map((request) => request.path), ['/datart/consulta/PV_CAJAS', '/datart/consulta/PV_CAJAS']);
    expect(requests.first.queryParameters['bloqNe'], -1);
    expect(requests.last.queryParameters.containsKey('bloqNe'), isFalse);
    expect(requests.every((request) => request.queryParameters['suc'] == 'DF01'), isTrue);
  });
}
