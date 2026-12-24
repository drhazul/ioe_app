import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/datart_api.dart';

void main() {
  test(
    'envía búsqueda completa a ruta de cotizaciones y conserva respuesta',
    () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              expect(options.path, '/datart/consulta/PV_CAJAS/captura-upc');
              expect(options.queryParameters, {
                'suc': 'DF01',
                'upc': '001234567890123456',
              });
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: [
                    {
                      'SUC': 'DF01',
                      'ART': '123',
                      'UPC': '001234567890123456',
                      'PVTA': 200,
                    },
                  ],
                ),
              );
            },
          ),
        );
      final result = await DatArtApi(
        dio,
      ).fetchQuickUpc(suc: 'df01', upc: '001234567890123456');
      expect(result.single.upc, '001234567890123456');
      expect(result.single.pvta, 200);
    },
  );

  test('envía 13 dígitos completos para regla interna del servidor', () async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.queryParameters['upc'], '1234567890123');
            expect(options.queryParameters.containsKey('prefijo12'), false);
            handler.resolve(
              Response(requestOptions: options, data: <dynamic>[]),
            );
          },
        ),
      );
    await DatArtApi(dio).fetchQuickUpc(suc: 'DF01', upc: '1234567890123');
  });
}
