import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/pago/pago_cotizacion_api.dart';

void main() {
  test('Pago de Servicios reads forms through the PV_CAJAS route', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'));
    RequestOptions? request;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          request = options;
          handler.resolve(Response<dynamic>(requestOptions: options, data: []));
        },
      ),
    );

    final items = await PsApi(
      dio,
    ).fetchFormasPagoCatalog(includeInactive: true);

    expect(request?.path, '/dat-form/consulta/PV_CAJAS');
    expect(request?.queryParameters, {'includeInactive': 'true'});
    expect(items, isEmpty);
  });

  test('cotizaciones reads forms through the PV_CAJAS route', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'));
    RequestOptions? request;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          request = options;
          handler.resolve(Response<dynamic>(requestOptions: options, data: []));
        },
      ),
    );

    final items = await PagoCotizacionApi(
      dio,
    ).fetchFormasPago(includeInactive: true);

    expect(request?.path, '/dat-form/consulta/PV_CAJAS');
    expect(request?.queryParameters, {'includeInactive': 'true'});
    expect(items, isEmpty);
  });
}
