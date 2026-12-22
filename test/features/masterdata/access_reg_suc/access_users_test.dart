import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_api.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

void main() {
  test(
    'Accesos conserva usuarios inactivos, sucursal y departamento',
    () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.path, '/access/users');
            expect(options.queryParameters['includeInactives'], 'true');
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {'IDUSUARIO': 1, 'USERNAME': 'uno', 'ESTATUS': 'INACTIVO'},
                    {
                      'IDUSUARIO': 2,
                      'USERNAME': 'dos',
                      'NOMBRE': ' Ana ',
                      'APELLIDOS': 'Díaz',
                      'SUC': 'DF01',
                      'SUC_DESC': 'Centro',
                      'DEPTO_NOMBRE': 'Ventas',
                      'ESTATUS': 'ACTIVO',
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
      final container = ProviderContainer(
        overrides: [accessApiProvider.overrideWith((ref) => AccessApi(dio))],
      );
      addTearDown(container.dispose);
      final users = await container.read(accessUsersProvider.future);
      expect(users.first.displayName, 'uno');
      expect(users.first.estatus, 'INACTIVO');
      expect(users.last.displayName, 'Ana Díaz');
      expect(users.last.suc, 'DF01');
      expect(users.last.sucDesc, 'Centro');
      expect(users.last.deptoNombre, 'Ventas');
    },
  );
}
