import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/facturacion_quadrum_api.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/facturacion_quadrum_providers.dart';

class TestAuth extends AuthController {
  TestAuth(super.ref);
  void setIdentity() => state = const AuthState(
    isLoading: false,
    isAuthenticated: true,
    userId: 1,
    username: 'u',
    suc: 'DF01',
    roleId: 3,
    mustChangePassword: false,
  );
}

final allowed = StateProvider<bool>((ref) => true);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  test(
    'listado QUADRUM deja de consultar al revocar R y recarga al recuperar',
    () async {
      var calls = 0;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) {
              calls++;
              h.resolve(
                Response(requestOptions: o, data: {'data': <dynamic>[]}),
              );
            },
          ),
        );
      late TestAuth auth;
      final c = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith((ref) => auth = TestAuth(ref)),
          cfdiQuadrumCrudPermissionProvider.overrideWith(
            (ref) async =>
                EffectiveFrontCrudPermission(canRead: ref.watch(allowed)),
          ),
          facturacionApiProvider.overrideWithValue(FacturacionApi(dio)),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(facturasPendientesProvider, (_, _) {});
      addTearDown(sub.close);
      await c.read(facturasPendientesProvider.future);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      auth.setIdentity();
      await c.read(facturasPendientesProvider.future);
      expect(calls, 1);
      c.read(allowed.notifier).state = false;
      expect((await c.read(facturasPendientesProvider.future)).data, isEmpty);
      expect(calls, 1);
      c.read(allowed.notifier).state = true;
      await c.read(facturasPendientesProvider.future);
      expect(calls, 2);
    },
  );
}
