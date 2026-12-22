import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/home/home_models.dart';
import 'package:ioe_app/features/home/home_providers.dart';
import 'package:ioe_app/features/masterdata/access/access_api.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/access/enrolamiento_front_page.dart';
import 'package:ioe_app/features/masterdata/access/enrolamiento_front_usuario_page.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';

void main() {
  for (final user in [false, true]) {
    for (final fails in [false, true]) {
      testWidgets(
        '${user ? 'Usuario' : 'Rol'}: ${fails ? 'fallo conserva' : 'éxito refresca'} permisos y menú',
        (tester) async {
          tester.view.physicalSize = const Size(1500, 1100);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var permissionLoads = 0;
          var menuLoads = 0;
          var requests = 0;
          final dio = Dio()
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (options, handler) {
                  requests++;
                  if (fails) {
                    handler.reject(DioException(requestOptions: options));
                  } else {
                    handler.resolve(
                      Response(requestOptions: options, statusCode: 200),
                    );
                  }
                },
              ),
            );
          const enrollment = FrontGroupEnrollment(
            idGrupmodFront: 2,
            grupoNombre: 'Grupo',
            activo: false,
            mods: [],
          );
          final container = ProviderContainer(
            overrides: [
              accessApiProvider.overrideWith((ref) => AccessApi(dio)),
              usersAdminCapabilityProvider.overrideWith((ref) async => true),
              masterDataTotalProvider.overrideWith((ref) async => true),
              accessRolesProvider.overrideWith(
                (ref) async => [
                  const AccessRole(
                    id: 1,
                    codigo: 'R',
                    nombre: 'Rol',
                    activo: true,
                  ),
                ],
              ),
              accessUsersProvider.overrideWith(
                (ref) async => [
                  const AccessUser(
                    id: 1,
                    username: 'test',
                    nombre: null,
                    apellidos: null,
                    mail: null,
                    estatus: 'ACTIVO',
                    idDepto: null,
                    deptoNombre: null,
                    suc: null,
                    sucDesc: null,
                  ),
                ],
              ),
              frontEnrollmentsProvider.overrideWith(
                (ref, id) async => [enrollment],
              ),
              frontUserEnrollmentsProvider.overrideWith(
                (ref, id) async => [enrollment],
              ),
              effectiveFrontCrudPermissionProvider.overrideWith((
                ref,
                query,
              ) async {
                permissionLoads++;
                return const EffectiveFrontCrudPermission();
              }),
              homeModulesProvider.overrideWith((ref) async {
                menuLoads++;
                return const HomeModulesResponse(
                  roleId: 1,
                  accesoTotal: false,
                  modulos: [],
                );
              }),
            ],
          );
          addTearDown(container.dispose);
          const query = EffectiveFrontCrudQuery(
            frontCode: 'F',
            backendCode: 'B',
          );
          final permissionSub = container.listen(
            effectiveFrontCrudPermissionProvider(query),
            (_, _) {},
            fireImmediately: true,
          );
          final menuSub = container.listen(
            homeModulesProvider,
            (_, _) {},
            fireImmediately: true,
          );
          addTearDown(permissionSub.close);
          addTearDown(menuSub.close);
          final adminSub = container.listen(
            usersAdminCapabilityProvider,
            (_, _) {},
          );
          final totalSub = container.listen(masterDataTotalProvider, (_, _) {});
          addTearDown(adminSub.close);
          addTearDown(totalSub.close);
          await container.read(usersAdminCapabilityProvider.future);
          await container.read(masterDataTotalProvider.future);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                home: user
                    ? const EnrolamientoFrontUsuarioPage()
                    : const EnrolamientoFrontPage(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(permissionLoads, 1);
          expect(menuLoads, 1);
          await tester.tap(find.byType(Switch));
          await tester.pumpAndSettle();
          expect(requests, 1);
          expect(permissionLoads, fails ? 1 : 2);
          expect(menuLoads, fails ? 1 : 2);
          if (fails) expect(find.textContaining('Error:'), findsOneWidget);
        },
      );
    }
  }
}
