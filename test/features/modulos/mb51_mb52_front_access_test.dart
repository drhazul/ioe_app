import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/mb51/mb51_api.dart';
import 'package:ioe_app/features/modulos/mb51/mb51_models.dart';
import 'package:ioe_app/features/modulos/mb51/mb51_providers.dart';
import 'package:ioe_app/features/modulos/mb52/mb52_api.dart';
import 'package:ioe_app/features/modulos/mb52/mb52_models.dart';
import 'package:ioe_app/features/modulos/mb52/mb52_providers.dart';

void main() {
  group('MB51 Front read permission', () {
    test('blocks API calls when effective Front permission denies R', () async {
      var apiCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              apiCalls++;
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  data: {'items': [], 'total': 0, 'page': 1, 'limit': 20},
                ),
              );
            },
          ),
        );
      final container = ProviderContainer(
        overrides: [
          mb51ApiProvider.overrideWithValue(Mb51Api(dio)),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_MB51',
              backendCode: 'datmb51',
            ),
          ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(mb51SearchProvider(const Mb51Filtros()).future),
        throwsA(isA<Exception>()),
      );

      expect(apiCalls, 0);
    });

    test('allows query when effective Front permission grants R', () async {
      var apiCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              apiCalls++;
              handler.resolve(
                Response<dynamic>(
                  requestOptions: options,
                  data: {'items': [], 'total': 0, 'page': 1, 'limit': 20},
                ),
              );
            },
          ),
        );
      final container = ProviderContainer(
        overrides: [
          mb51ApiProvider.overrideWithValue(Mb51Api(dio)),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_MB51',
              backendCode: 'datmb51',
            ),
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(mb51SearchProvider(const Mb51Filtros()).future);

      expect(apiCalls, 1);
    });
  });

  group('MB52 Front read permission', () {
    test('blocks API calls when effective Front permission denies R', () async {
      var apiCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              apiCalls++;
              handler.resolve(
                Response<dynamic>(requestOptions: options, data: []),
              );
            },
          ),
        );
      final container = ProviderContainer(
        overrides: [
          mb52ApiProvider.overrideWithValue(Mb52Api(dio)),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_MB52',
              backendCode: 'datmb52',
            ),
          ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(mb52ResumenProvider(const Mb52Filtros()).future),
        throwsA(isA<Exception>()),
      );

      expect(apiCalls, 0);
    });

    test('allows query when effective Front permission grants R', () async {
      var apiCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              apiCalls++;
              handler.resolve(
                Response<dynamic>(requestOptions: options, data: []),
              );
            },
          ),
        );
      final container = ProviderContainer(
        overrides: [
          mb52ApiProvider.overrideWithValue(Mb52Api(dio)),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_MB52',
              backendCode: 'datmb52',
            ),
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(mb52ResumenProvider(const Mb52Filtros()).future);

      expect(apiCalls, 1);
    });
  });
}
