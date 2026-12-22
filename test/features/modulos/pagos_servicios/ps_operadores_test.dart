import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_api.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_providers.dart';

void main() {
  for (final create in [false, true]) {
    test('Directorio de alta PS con lectura y C=$create', () async {
      final paths = <String>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            paths.add(options.path);
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'items': [
                    {
                      'username': 'OPV01',
                      'suc': 'DF02',
                      'rolCodigo': 'OPV',
                      'displayName': 'Ana',
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
      final container = ProviderContainer(
        overrides: [
          psApiProvider.overrideWith((ref) => PsApi(dio)),
          psCrudProvider.overrideWith(
            (ref) async =>
                EffectiveFrontCrudPermission(canRead: true, canCreate: create),
          ),
        ],
      );
      addTearDown(container.dispose);
      final result = container.read(psOperadoresAltaProvider.future);
      if (create) {
        expect((await result).single.username, 'OPV01');
        expect(paths, ['/ps/operadores-alta']);
      } else {
        await expectLater(result, throwsStateError);
        expect(paths, isEmpty);
      }
    });
  }
}
