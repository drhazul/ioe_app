import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/masterdata/access/access_api.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

class TestAuth extends AuthController {
  TestAuth(super.ref);
  @override
  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async =>
      null;
  void setIdentity(AuthState value) => state = value;
}

AuthState identity(int? id) => AuthState(
  isLoading: false,
  isAuthenticated: id != null,
  userId: id,
  username: id == null ? null : 'user$id',
  suc: 'DF01',
  roleId: 3,
  mustChangePassword: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  const query = EffectiveFrontCrudQuery(
    frontCode: 'MOD_VENTAS',
    backendCode: 'MOD_VENTAS',
  );
  test('sesión, cambio de usuario y respuesta anterior tardía', () async {
    final pending = <Completer<Response<dynamic>>>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final result = Completer<Response<dynamic>>();
          pending.add(result);
          result.future.then(handler.resolve);
        },
      ),
    );
    late TestAuth auth;
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith((ref) => auth = TestAuth(ref)),
        accessApiProvider.overrideWithValue(AccessApi(dio)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      effectiveFrontCrudPermissionProvider(query),
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    expect(
      (await container.read(
        effectiveFrontCrudPermissionProvider(query).future,
      )).canRead,
      false,
    );
    expect(pending, isEmpty);
    auth.setIdentity(identity(1));
    container.read(effectiveFrontCrudPermissionProvider(query));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(pending.length, 1);
    auth.setIdentity(identity(2));
    container.read(effectiveFrontCrudPermissionProvider(query));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(pending.length, 2);
    Response<dynamic> response(bool canRead) => Response(
      requestOptions: RequestOptions(path: '/access/me/permisos-crud'),
      data: {
        'data': {'canRead': canRead},
      },
      statusCode: 200,
    );
    pending[1].complete(response(false));
    expect(
      (await container.read(
        effectiveFrontCrudPermissionProvider(query).future,
      )).canRead,
      false,
    );
    pending[0].complete(response(true));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(
      container
          .read(effectiveFrontCrudPermissionProvider(query))
          .valueOrNull
          ?.canRead,
      false,
    );
    auth.setIdentity(identity(null));
    expect(
      (await container.read(
        effectiveFrontCrudPermissionProvider(query).future,
      )).canRead,
      false,
    );
    expect(pending.length, 2);
  });
}
