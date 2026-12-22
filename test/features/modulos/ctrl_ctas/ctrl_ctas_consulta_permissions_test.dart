import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/ctrl_ctas/ctrl_ctas_consulta_page.dart';
import 'package:ioe_app/features/modulos/ctrl_ctas/ctrl_ctas_models.dart';
import 'package:ioe_app/features/modulos/ctrl_ctas/ctrl_ctas_resumen_cliente_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _permissionQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_CONS_CTAS',
  backendCode: 'ctrl-ctas',
);
const _summaryPath = '/ctrl-ctas/consulta/resumen-cliente';

void main() {
  testWidgets('sin R muestra denegación y no llama ninguna API', (
    tester,
  ) async {
    final adapter = _CtrlCtasAdapter();
    final dio = _dio(adapter);
    final queries = <EffectiveFrontCrudQuery>[];
    final router = _router();
    addTearDown(router.dispose);
    addTearDown(() => dio.close(force: true));
    _configureViewport(tester);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            queries.add(query);
            return const EffectiveFrontCrudPermission(canCreate: true);
          }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para Control de Cuentas.'),
      findsOneWidget,
    );
    expect(adapter.requests, isEmpty);
    expect(queries, [_permissionQuery]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con R conserva consulta al aplicar filtros y navegación', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final adapter = _CtrlCtasAdapter();
    final dio = _dio(adapter);
    final queries = <EffectiveFrontCrudQuery>[];
    final router = _router();
    addTearDown(router.dispose);
    addTearDown(() => dio.close(force: true));
    _configureViewport(tester);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            queries.add(query);
            return const EffectiveFrontCrudPermission(canRead: true);
          }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ticket/Folio (IDFOL)'), findsOneWidget);
    expect(_requestsTo(adapter, _summaryPath), isEmpty);
    expect(queries, [_permissionQuery]);

    await tester.enterText(find.byType(TextField).at(1), 'VF-123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consultar'));
    await tester.pumpAndSettle();

    expect(find.text('Resumen por Deudor'), findsOneWidget);
    final summaryRequests = _requestsTo(adapter, _summaryPath);
    expect(summaryRequests, hasLength(1));
    expect(
      Map<String, dynamic>.from(summaryRequests.single.data as Map)['idfols'],
      ['VF-123'],
    );
    expect(tester.takeException(), isNull);
  });
}

GoRouter _router() => GoRouter(
  initialLocation: '/consulta-cuentas',
  routes: [
    GoRoute(
      path: '/consulta-cuentas',
      builder: (_, _) => const CtrlCtasConsultaPage(),
    ),
    GoRoute(
      path: '/ctrl-ctas/resumen-cliente',
      builder: (_, state) {
        final extra = state.extra;
        final filtros = extra is CtrlCtasFiltros
            ? extra
            : extra is Map
            ? CtrlCtasFiltros.fromJson(Map<String, dynamic>.from(extra))
            : const CtrlCtasFiltros();
        return CtrlCtasResumenClientePage(filtros: filtros);
      },
    ),
  ],
);

void _configureViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1600, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

List<RequestOptions> _requestsTo(_CtrlCtasAdapter adapter, String path) =>
    adapter.requests.where((request) => request.path == path).toList();

Dio _dio(_CtrlCtasAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://ctrl-ctas.test'))
      ..httpClientAdapter = adapter;

class _CtrlCtasAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Object payload = switch (options.path) {
      '/dat-suc' => const <Object>[],
      '/ctrl-ctas/config' => const <String, Object>{
        'hasIdopv': false,
        'isAdmin': true,
      },
      '/ctrl-ctas/catalog/ctas' ||
      '/ctrl-ctas/catalog/clientes' => const <Object>[],
      _summaryPath => const <Object>[],
      '/ctrl-ctas/consulta/resumen-transaccion' ||
      '/ctrl-ctas/consulta/detalle' => const <Object>[],
      _ => throw StateError(
        'Unexpected request: ${options.method} ${options.path}',
      ),
    };
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
