import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/reimprticket/reimpresion_api.dart';

void main() {
  test(
    'Reimpresión obtiene operadores sin descargar el directorio general',
    () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.path, '/pvctrfolasvr/reimpresion/operadores');
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'items': [
                    {
                      'username': ' OPV01 ',
                      'suc': 'DF02',
                      'rolCodigo': 'OPV',
                      'rolNombre': 'Operador',
                      'estatus': 'ACTIVO',
                      'displayName': 'Ana',
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
      final row = (await ReimpresionApi(dio).fetchOperadores()).single;
      expect(row.username, 'OPV01');
      expect(row.suc, 'DF02');
      expect(row.rolCodigo, 'OPV');
      expect(row.rolNombre, 'Operador');
      expect(row.estatus, 'ACTIVO');
      expect(row.displayName, 'Ana');
    },
  );
}
