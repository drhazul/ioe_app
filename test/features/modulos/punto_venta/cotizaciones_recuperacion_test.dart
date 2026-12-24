import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AuthTest extends AuthController {
  _AuthTest(super.ref) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      userId: 5003,
      username: '5001',
      suc: 'DF01',
      roleId: 12008,
      mustChangePassword: false,
    );
  }
  @override
  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async =>
      'test';
  @override
  Future<void> refreshSessionPolicy() async {}
}

void main() {
  testWidgets('conserva clave tras timeout y recupera sin cambiarla', (
    tester,
  ) async {
    const requestId = '7abb0ed3-87c5-49f4-9baa-279d670d8789';
    SharedPreferences.setMockInitialValues({
      'pv_cotizacion_creacion_pendiente_v1_5003': jsonEncode({
        'requestId': requestId,
        'suc': 'DF01',
        'opv': '5001',
        'terminal': 'T1',
        'cliente': 42,
      }),
    });
    final calls = <RequestOptions>[];
    var posts = 0;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          calls.add(options);
          if (options.method == 'POST' && ++posts == 1) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.receiveTimeout,
              ),
            );
            return;
          }
          final data = options.path.endsWith('/alcance')
              ? {
                  'accesoTotal': false,
                  'sucursales': ['DF01'],
                  'suc': 'DF01',
                  'opv': '5001',
                  'canCreate': true,
                  'canUpdate': true,
                }
              : options.method == 'POST'
              ? {'IDFOL': 'DF01-TEST', 'CLIEN': 42, 'SUC': 'DF01'}
              : [];
          handler.resolve(
            Response(requestOptions: options, data: data, statusCode: 200),
          );
        },
      ),
    );
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const CotizacionesPage()),
        GoRoute(
          path: '/punto-venta/cotizaciones/:folio/detalle',
          builder: (_, _) => const Scaffold(body: Text('Detalle')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => _AuthTest(ref)),
          cotizacionesApiProvider.overrideWith((ref) => CotizacionesApi(dio)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Solicitud sin confirmar'), findsOneWidget);
    await tester.tap(find.text('Recuperar'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('pv_cotizacion_creacion_pendiente_v1_5003'),
      isNotNull,
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recuperar'));
    await tester.pumpAndSettle();
    expect(
      calls.where((c) => c.method == 'POST').map((c) => c.data['REQUEST_ID']),
      [requestId, requestId],
    );
    expect(find.text('Detalle'), findsOneWidget);
    expect(prefs.getString('pv_cotizacion_creacion_pendiente_v1_5003'), isNull);
  });
}
