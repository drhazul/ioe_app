import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_api.dart';

void main() {
  test('crea cotización y cliente en una sola solicitud', () async {
    final dio = Dio();
    final calls = <RequestOptions>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          calls.add(request);
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 201,
              data: {'IDFOL': 'DF01-TEST', 'CLIEN': 42, 'SUC': 'DF01'},
            ),
          );
        },
      ),
    );
    final result = await CotizacionesApi(dio).createCotizacionAuto(
      suc: 'DF01',
      opv: '5001',
      ter: 'T1',
      cliente: 42,
      requestId: 'req-1',
    );
    expect(result.idfol, 'DF01-TEST');
    expect(result.clien, 42);
    expect(calls, hasLength(1));
    expect(calls.single.path, '/pvctrfolasvr/auto');
    expect(calls.single.data, {
      'SUC': 'DF01',
      'OPV': '5001',
      'TER': 'T1',
      'CLIEN': 42,
      'REQUEST_ID': 'req-1',
    });
  });
}
