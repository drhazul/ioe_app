import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/mb52/mb52_api.dart';

void main() {
  test('loads only assigned MB52 branches from module endpoint', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'));
    String? requestedPath;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requestedPath = options.path;
          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              data: [
                {'SUC': 'DF06', 'DESC': 'Norte'},
              ],
            ),
          );
        },
      ),
    );

    final sucursales = await Mb52Api(dio).getSucursales();

    expect(requestedPath, '/dat-mb52/sucursales');
    expect(sucursales, hasLength(1));
    expect(sucursales.single.suc, 'DF06');
    expect(sucursales.single.desc, 'Norte');
  });

  test('loads warehouse catalog through the MB52 Front context', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'));
    String? requestedPath;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requestedPath = options.path;
          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              data: [
                {'ALMACEN': '002', 'DESCRIPCION': 'Recepción', 'ACTIVO': true},
              ],
            ),
          );
        },
      ),
    );

    final almacenes = await Mb52Api(dio).getAlmacenes();

    expect(requestedPath, '/dat-almacen/consulta/DAT_JAA_MB52');
    expect(almacenes, hasLength(1));
    expect(almacenes.single.almacen, '002');
    expect(almacenes.single.descripcion, 'Recepción');
  });
}
