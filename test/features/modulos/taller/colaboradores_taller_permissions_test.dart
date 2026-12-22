import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/taller/colaboradores_taller/colaboradores_taller_page.dart';

const _colaboradoresPath = '/ordenes-trabajo/taller-colaboradores';

void main() {
  test('uses effective Front and Backend permission pair', () {
    expect(colaboradoresTallerPermissionQuery.frontCode, 'DAT_JAO_COLABORADOR');
    expect(colaboradoresTallerPermissionQuery.backendCode, 'ordenes-trabajo');
  });

  testWidgets(
    'without R denies page and does not list, even with full-access flag',
    (tester) async {
      final adapter = _ColaboradoresAdapter();
      final dio = _dio(adapter);
      await _pumpPage(
        tester,
        dio,
        const EffectiveFrontCrudPermission(
          canCreate: true,
          canUpdate: true,
          accesoTotal: true,
        ),
      );

      expect(
        find.text('No tienes permiso de lectura para colaboradores de taller.'),
        findsOneWidget,
      );
      expect(adapter.requests, isEmpty);
      expect(find.text('Nuevo colaborador'), findsNothing);
      dio.close(force: true);
    },
  );

  testWidgets(
    'R only lists authorized branch rows and hides every write action',
    (tester) async {
      final adapter = _ColaboradoresAdapter();
      final dio = _dio(adapter);
      await _pumpPage(
        tester,
        dio,
        const EffectiveFrontCrudPermission(canRead: true),
      );

      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('No visible'), findsNothing);
      expect(find.text('Nuevo colaborador'), findsNothing);
      expect(find.text('Editar'), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(
        adapter.requests.where((request) => request.method == 'GET').length,
        1,
      );
      dio.close(force: true);
    },
  );

  testWidgets('R+C can create only with a sucursal returned as authorized', (
    tester,
  ) async {
    final adapter = _ColaboradoresAdapter();
    final dio = _dio(adapter);
    await _pumpPage(
      tester,
      dio,
      const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
    );

    expect(find.text('Nuevo colaborador'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    await tester.tap(find.text('Nuevo colaborador'));
    await tester.pumpAndSettle();

    final dropdowns = find.byType(DropdownButtonFormField<String>);
    await tester.tap(dropdowns.last);
    await tester.pumpAndSettle();
    expect(find.text('DF01 - Centro autorizado'), findsWidgets);
    expect(find.text('DF02 - Otra sucursal'), findsNothing);
    await tester.tap(find.text('DF01 - Centro autorizado').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre').last,
      'Grace',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Apellido paterno').last,
      'Hopper',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Apellido materno').last,
      'Murray',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final creates = adapter.requests
        .where(
          (request) =>
              request.method == 'POST' && request.path == _colaboradoresPath,
        )
        .toList();
    expect(creates, hasLength(1));
    expect(_requestBody(creates.single)['suc'], 'DF01');
    expect(
      adapter.requests.where((request) => request.method == 'PATCH'),
      isEmpty,
    );
    dio.close(force: true);
  });

  testWidgets('R+U can edit data and change status, but cannot create', (
    tester,
  ) async {
    final adapter = _ColaboradoresAdapter();
    final dio = _dio(adapter);
    await _pumpPage(
      tester,
      dio,
      const EffectiveFrontCrudPermission(canRead: true, canUpdate: true),
    );

    expect(find.text('Nuevo colaborador'), findsNothing);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(
      adapter.requests.any(
        (request) =>
            request.method == 'PATCH' &&
            request.path == '$_colaboradoresPath/5101',
      ),
      isTrue,
    );
    final statusUpdates = adapter.requests.where(
      (request) =>
          request.method == 'PATCH' &&
          request.path == '$_colaboradoresPath/5101/estatus',
    );
    expect(statusUpdates, hasLength(1));
    expect(_requestBody(statusUpdates.single)['estatus'], 'INACTIVO');
    expect(
      adapter.requests.where(
        (request) =>
            request.method == 'POST' && request.path == _colaboradoresPath,
      ),
      isEmpty,
    );
    dio.close(force: true);
  });

  testWidgets('does not infer authorized branches from returned items', (
    tester,
  ) async {
    final adapter = _ColaboradoresAdapter(authorizedSucursales: const []);
    final dio = _dio(adapter);
    await _pumpPage(
      tester,
      dio,
      const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
    );

    expect(
      find.text('No tienes sucursales autorizadas para colaboradores.'),
      findsOneWidget,
    );
    expect(find.text('Ada'), findsNothing);
    expect(find.text('Nuevo colaborador'), findsNothing);
    expect(
      adapter.requests.where((request) => request.method == 'GET'),
      hasLength(1),
    );
    dio.close(force: true);
  });
}

Future<void> _pumpPage(
  WidgetTester tester,
  Dio dio,
  EffectiveFrontCrudPermission permission,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1600, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(dio),
        effectiveFrontCrudPermissionProvider(
          colaboradoresTallerPermissionQuery,
        ).overrideWith((ref) async => permission),
      ],
      child: const MaterialApp(home: ColaboradoresTallerPage()),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Dio _dio(_ColaboradoresAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://colaboradores.test'))
      ..httpClientAdapter = adapter;

Map<String, dynamic> _requestBody(RequestOptions request) {
  final data = request.data;
  if (data is Map) return Map<String, dynamic>.from(data);
  if (data is String && data.isNotEmpty) {
    return Map<String, dynamic>.from(jsonDecode(data) as Map);
  }
  return const {};
}

class _ColaboradoresAdapter implements HttpClientAdapter {
  _ColaboradoresAdapter({this.authorizedSucursales = const ['DF01']});

  final List<String> authorizedSucursales;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final payload = options.method == 'GET'
        ? {
            'items': [
              {
                'idopv': '5101',
                'nomb': 'Ada',
                'apelp': 'Lovelace',
                'apelm': 'Byron',
                'suc': 'DF01',
                'depto': 'TALLER',
                'estatus': 'ACTIVO',
              },
              {
                'idopv': '5102',
                'nomb': 'No visible',
                'apelp': 'Other branch',
                'apelm': '',
                'suc': 'DF02',
                'depto': 'TALLER',
                'estatus': 'INACTIVO',
              },
            ],
            'sucursales': authorizedSucursales
                .map(
                  (suc) => {
                    'suc': suc,
                    'desc': suc == 'DF01'
                        ? 'Centro autorizado'
                        : 'Otra sucursal',
                  },
                )
                .toList(),
          }
        : <String, dynamic>{'ok': true};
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
