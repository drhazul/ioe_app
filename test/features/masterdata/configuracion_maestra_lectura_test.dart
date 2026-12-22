import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/datos_maestros/configuracion_maestra_api.dart';

void main() {
  for (final status in [401, 403, 404]) {
    test('configuración maestra con respuesta $status', () async {
      final calls = <String>[];
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              calls.add(options.path);
              if (calls.length == 1) {
                handler.reject(
                  DioException(
                    requestOptions: options,
                    response: Response(
                      requestOptions: options,
                      statusCode: status,
                    ),
                  ),
                );
                return;
              }
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: options.path.endsWith('/empresa')
                      ? {'nombreEmpresa': 'IOE', 'nitEmpresa': '123'}
                      : [],
                ),
              );
            },
          ),
        );
      final result = ConfiguracionMaestraApi(dio).fetchConfiguracionMaestra();
      if (status == 404) {
        final config = await result;
        expect(config.nombreEmpresa, 'IOE');
        expect(config.nitEmpresa, '123');
        expect(calls.last, '/masterdata/configuracion-maestra/empresa');
      } else {
        await expectLater(result, throwsA(isA<DioException>()));
        expect(calls.length, 1);
      }
      expect(calls, isNot(contains('/sucursales')));
    });
  }
}
