import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/mermas_autorizadas_page.dart';

const _permissionQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_MERMA_AUTORIZADAS',
  backendCode: 'mermas-autorizadas',
);
const _listPath = '/ordenes-trabajo/mermas-autorizadas';
const _filtersPath = '/ordenes-trabajo/mermas-autorizadas/filtros';
const _excelPath = '/ordenes-trabajo/mermas-autorizadas/excel';

void main() {
  testWidgets(
    'without R denies page and does not list, load filters, or export',
    (tester) async {
      final adapter = _MermasAutorizadasAdapter();
      final dio = _dio(adapter);
      await _pumpPage(
        tester,
        dio,
        const EffectiveFrontCrudPermission(canCreate: true, canUpdate: true),
      );

      expect(
        find.text('No tienes permiso de lectura para Mermas autorizadas.'),
        findsOneWidget,
      );
      expect(_requestsTo(adapter, _listPath), isEmpty);
      expect(_requestsTo(adapter, _filtersPath), isEmpty);
      expect(_requestsTo(adapter, _excelPath), isEmpty);
      expect(find.text('Descargar Excel'), findsNothing);
      dio.close(force: true);
    },
  );

  testWidgets('with R waits for Apply filters and loads catalogs after rows', (
    tester,
  ) async {
    final adapter = _MermasAutorizadasAdapter();
    final dio = _dio(adapter);
    await _pumpPage(
      tester,
      dio,
      const EffectiveFrontCrudPermission(canRead: true),
    );

    expect(find.text('Aplicar filtros'), findsOneWidget);
    expect(_requestsTo(adapter, _listPath), isEmpty);
    expect(_requestsTo(adapter, _filtersPath), isEmpty);

    await tester.tap(find.text('Aplicar filtros'));
    await tester.pumpAndSettle();

    expect(_requestsTo(adapter, _listPath), hasLength(1));
    expect(_requestsTo(adapter, _filtersPath), hasLength(1));
    expect(
      adapter.requests.indexWhere((request) => request.path == _listPath),
      lessThan(
        adapter.requests.indexWhere((request) => request.path == _filtersPath),
      ),
    );
    expect(find.text('No se encontraron mermas autorizadas.'), findsOneWidget);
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
          _permissionQuery,
        ).overrideWith((ref) async => permission),
      ],
      child: const MaterialApp(home: MermasAutorizadasPage()),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

List<RequestOptions> _requestsTo(
  _MermasAutorizadasAdapter adapter,
  String path,
) => adapter.requests.where((request) => request.path == path).toList();

Dio _dio(_MermasAutorizadasAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://mermas-autorizadas.test'))
      ..httpClientAdapter = adapter;

class _MermasAutorizadasAdapter implements HttpClientAdapter {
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
      _listPath => const <String, Object>{
        'items': <Object>[],
        'total': 0,
        'page': 1,
        'pageSize': 25,
      },
      _filtersPath => const <String, Object>{
        'filterOptions': {
          'tipos': <Object>[],
          'laboratorios': <Object>[],
          'asignados': <Object>[],
        },
      },
      _excelPath => const <String, Object>{},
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
