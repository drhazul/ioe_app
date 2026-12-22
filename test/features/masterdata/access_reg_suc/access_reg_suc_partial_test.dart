import 'dart:async';
import 'package:dio/dio.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/masterdata/access/access_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';
import 'package:ioe_app/features/masterdata/access_reg_suc/access_reg_suc_api.dart';
import 'package:ioe_app/features/masterdata/access_reg_suc/access_reg_suc_models.dart';
import 'package:ioe_app/features/masterdata/access_reg_suc/access_reg_suc_page.dart';
import 'package:ioe_app/features/masterdata/access_reg_suc/access_reg_suc_providers.dart';

class TestAuth extends AuthController {
  TestAuth(super.ref);
  @override
  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async =>
      null;
  void setIdentity(int id) => state = AuthState(
    isLoading: false,
    isAuthenticated: true,
    userId: id,
    username: 'user$id',
    suc: 'DF01',
    roleId: 0,
    mustChangePassword: false,
  );
}

final adminAllowed = StateProvider<bool>((ref) => true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  testWidgets('fallo parcial al eliminar refresca listado', (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var deletes = 0;
    var loads = 0;
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            if (o.method == 'DELETE' && ++deletes == 1) {
              h.resolve(Response(requestOptions: o, statusCode: 200));
            } else {
              h.reject(
                DioException(
                  requestOptions: o,
                  response: Response(requestOptions: o, statusCode: 500),
                ),
              );
            }
          },
        ),
      );
    AccessRegSucModel row(String suc) => AccessRegSucModel(
      modulo: 'VENTAS',
      usuario: 'uno',
      suc: suc,
      activo: true,
      fcnr: null,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          masterDataTotalProvider.overrideWith((ref) async => true),
          accessUsersProvider.overrideWith((ref) async => []),
          frontModulosProvider.overrideWith((ref) async => []),
          accessRegSucApiProvider.overrideWithValue(AccessRegSucApi(dio)),
          accessRegSucListProvider.overrideWith((ref, filters) async {
            loads++;
            return deletes == 0 ? [row('DF01'), row('DF02')] : [row('DF02')];
          }),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(usersAdminCapabilityProvider);
              ref.watch(masterDataTotalProvider);
              return const AccessRegSucPage();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(AccessRegSucPage));
    await ProviderScope.containerOf(
      context,
    ).read(usersAdminCapabilityProvider.future);
    await tester.pump();
    await tester.tap(find.byTooltip('Eliminar vínculos'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(deletes, 2);
    expect(loads, greaterThan(1));
    expect(
      find.textContaining('Se eliminaron algunos vínculos'),
      findsOneWidget,
    );
  });
  testWidgets('cambiar identidad desmonta contenido administrativo', (
    tester,
  ) async {
    late TestAuth auth;
    var disposed = 0;
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith((ref) => auth = TestAuth(ref)),
        masterDataTotalProvider.overrideWith((ref) async => true),
        usersAdminCapabilityProvider.overrideWith((ref) async => true),
      ],
    );
    addTearDown(container.dispose);
    auth = container.read(authControllerProvider.notifier) as TestAuth;
    auth.setIdentity(1);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: AccessConfigPage(_Probe(onDispose: () => disposed++)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('contenido'), findsOneWidget);
    auth.setIdentity(2);
    await tester.pumpAndSettle();
    expect(disposed, 1);
    expect(find.text('contenido'), findsOneWidget);
  });

  testWidgets('revocar ADMIN durante lote detiene segunda eliminación', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<Response<dynamic>>();
    var deletes = 0;
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            deletes++;
            pending.future.then(h.resolve);
          },
        ),
      );
    AccessRegSucModel row(String suc) => AccessRegSucModel(
      modulo: 'VENTAS',
      usuario: 'uno',
      suc: suc,
      activo: true,
      fcnr: null,
    );
    final container = ProviderContainer(
      overrides: [
        usersAdminCapabilityProvider.overrideWith(
          (ref) async => ref.watch(adminAllowed),
        ),
        masterDataTotalProvider.overrideWith((ref) async => true),
        accessUsersProvider.overrideWith((ref) async => []),
        frontModulosProvider.overrideWith((ref) async => []),
        accessRegSucApiProvider.overrideWithValue(AccessRegSucApi(dio)),
        accessRegSucListProvider.overrideWith(
          (ref, filters) async => [row('DF01'), row('DF02')],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(usersAdminCapabilityProvider);
              ref.watch(masterDataTotalProvider);
              return const AccessRegSucPage();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar vínculos'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(deletes, 1);
    container.read(adminAllowed.notifier).state = false;
    await tester.pumpAndSettle();
    pending.complete(
      Response(requestOptions: RequestOptions(path: '/test'), statusCode: 200),
    );
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(
      find.textContaining('Se eliminaron algunos vínculos'),
      findsOneWidget,
    );
  });
}

class _Probe extends StatefulWidget {
  const _Probe({required this.onDispose});
  final VoidCallback onDispose;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Text('contenido');
}
