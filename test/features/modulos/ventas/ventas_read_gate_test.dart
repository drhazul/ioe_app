import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/masterdata/access/access_api.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_read_gate.dart';

class TestAuth extends AuthController {
  TestAuth(super.ref);
  void identity(int id) => state = AuthState(
    isLoading: false,
    isAuthenticated: true,
    userId: id,
    username: 'user$id',
    suc: 'DF01',
    roleId: 3,
    mustChangePassword: false,
  );
}

void main() {
  testWidgets('desmonta ventas al cambiar identidad o revocar y recarga', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final pending = <Completer<Response<dynamic>>>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final request = Completer<Response<dynamic>>();
            pending.add(request);
            request.future.then(handler.resolve);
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
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: VentasReadGate(child: Text('contenido ventas')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    auth.identity(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    Response<dynamic> response(bool read) => Response(
      requestOptions: RequestOptions(path: '/access/me/permisos-crud'),
      data: {
        'data': {'canRead': read},
      },
      statusCode: 200,
    );
    pending.last.complete(response(true));
    await tester.pumpAndSettle();
    expect(find.text('contenido ventas'), findsOneWidget);
    auth.identity(2);
    await tester.pump();
    expect(find.text('contenido ventas'), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    pending.last.complete(response(false));
    await tester.pumpAndSettle();
    expect(find.textContaining('No tienes permiso'), findsOneWidget);
    auth.identity(3);
    await tester.pump();
    expect(find.text('contenido ventas'), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    pending.last.complete(response(true));
    await tester.pumpAndSettle();
    expect(find.text('contenido ventas'), findsOneWidget);
  });
}
