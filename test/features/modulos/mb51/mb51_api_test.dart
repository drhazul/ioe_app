import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/mb51/mb51_api.dart';

void main() {
  test('loads only assigned MB51 branches from module endpoint', () async {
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
                {'SUC': 'DF01', 'DESC': 'Centro'},
              ],
            ),
          );
        },
      ),
    );

    final sucursales = await Mb51Api(dio).getSucursales();

    expect(requestedPath, '/dat-mb51/sucursales');
    expect(sucursales, hasLength(1));
    expect(sucursales.single.suc, 'DF01');
    expect(sucursales.single.desc, 'Centro');
  });

  test('loads warehouse catalog through the MB51 Front context', () async {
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
                {'ALMACEN': '001', 'DESCRIPCION': 'Principal', 'ACTIVO': true},
              ],
            ),
          );
        },
      ),
    );

    final almacenes = await Mb51Api(dio).getAlmacenes();

    expect(requestedPath, '/dat-almacen/consulta/DAT_JAA_MB51');
    expect(almacenes, hasLength(1));
    expect(almacenes.single.almacen, '001');
    expect(almacenes.single.descripcion, 'Principal');
  });

  test('loads movement classes through the MB51 Front context', () async {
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
                {'CLSM': 204, 'DESCRIPCION': 'Consumo de merma'},
              ],
            ),
          );
        },
      ),
    );

    final clases = await Mb51Api(dio).getClasesMovimiento();

    expect(requestedPath, '/dat-cmov/consulta/DAT_JAA_MB51');
    expect(clases, hasLength(1));
  });
}
