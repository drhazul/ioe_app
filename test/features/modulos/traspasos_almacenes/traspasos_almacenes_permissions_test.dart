import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/access_reg_suc/access_reg_suc_providers.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/data/traspasos_almacenes_api.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/data/traspasos_jrq_api.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/presentation/dialogs/traspaso_articulos_picker_dialog.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/presentation/pages/traspasos_almacenes_page.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/providers/traspasos_almacenes_provider.dart';

void main() {
  test(
    'reasignar sucursales refresca Traspasos aun con R sin cambios',
    () async {
      const path = '/traspasos-almacenes/catalogos/sucursales';
      final adapter = _RecordingAdapter(
        responses: {
          path: [
            {'suc': 'DF14', 'nombre': 'Córdoba Centro'},
          ],
        },
      );
      final dio = _dio(adapter);
      addTearDown(() => dio.close(force: true));
      final container = ProviderContainer(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider.overrideWith(
            (ref, query) async =>
                const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
      );
      addTearDown(container.dispose);
      final catalog = traspasosAlmacenesSucursalesProvider;
      final listener = container.listen(catalog, (_, _) {});
      addTearDown(listener.close);
      expect(await container.read(catalog.future), hasLength(1));
      adapter.responses[path] = [];
      invalidateBranchAssignments(container);
      expect(await container.read(catalog.future), isEmpty);
      expect(adapter.requests, hasLength(2));
    },
  );

  test('R=0 blocks every GET before HTTP', () async {
    final adapter = _RecordingAdapter();
    final api = _api(
      adapter,
      const EffectiveFrontCrudPermission(
        canCreate: true,
        canUpdate: true,
        canDelete: true,
      ),
    );

    await expectLater(
      api.fetch(tipo: '001', page: 1, limit: 30),
      throwsA(isA<StateError>()),
    );
    await expectLater(api.fetchHistory(), throwsA(isA<StateError>()));
    await expectLater(api.fetchArticles('D1'), throwsA(isA<StateError>()));
    await expectLater(
      api.fetchSourceArticles(
        documento: 'F1',
        almacenSalida: '002',
        almacenEntrada: '001',
        sucursalSalida: 'DF14',
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(api.fetchSucursales(), throwsA(isA<StateError>()));

    expect(adapter.requests, isEmpty);
    adapter.close(force: true);
  });

  test('C=0 blocks document and article creation before HTTP', () async {
    final adapter = _RecordingAdapter();
    final api = _api(
      adapter,
      const EffectiveFrontCrudPermission(canRead: true),
    );

    await expectLater(
      api.create(
        almacenSalida: '002',
        almacenEntrada: '001',
        sucursalSalida: 'DF14',
        sucursalEntrada: 'DF14',
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      api.addArticles('D1', const [
        {'art': 'A1', 'cantidad': 1},
      ]),
      throwsA(isA<StateError>()),
    );

    expect(adapter.requests, isEmpty);
    adapter.close(force: true);
  });

  test(
    'U=0 blocks quantity, selection, and status updates before HTTP',
    () async {
      final adapter = _RecordingAdapter();
      final api = _api(
        adapter,
        const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
      );

      await expectLater(
        api.updateArticleQuantity('D1', 7, 2),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        api.updateArticleSelection('D1', confirm: true, articleIds: const [7]),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        api.updateStatus('D1', 'LIBERADO'),
        throwsA(isA<StateError>()),
      );

      expect(adapter.requests, isEmpty);
      adapter.close(force: true);
    },
  );

  test('D=0 blocks article removal before HTTP', () async {
    final adapter = _RecordingAdapter();
    final api = _api(
      adapter,
      const EffectiveFrontCrudPermission(canRead: true, canUpdate: true),
    );

    await expectLater(api.removeArticle('D1', 7), throwsA(isA<StateError>()));

    expect(adapter.requests, isEmpty);
    adapter.close(force: true);
  });

  testWidgets('without R hides page operations and performs no requests', (
    tester,
  ) async {
    final adapter = _RecordingAdapter();
    final dio = _dio(adapter);
    await _pumpPage(
      tester,
      dio,
      const EffectiveFrontCrudPermission(
        canCreate: true,
        canUpdate: true,
        canDelete: true,
      ),
    );

    expect(
      find.text('No tienes permiso de consulta para Traspasos.'),
      findsOneWidget,
    );
    expect(find.text('Aplicar filtros'), findsNothing);
    expect(adapter.requests, isEmpty);
    dio.close(force: true);
  });

  testWidgets(
    'branch selector renders API-authorized options without allowlist',
    (tester) async {
      final adapter = _RecordingAdapter(
        responses: {
          '/traspasos-almacenes/catalogos/sucursales': const [
            {'suc': 'DF14', 'nombre': 'Córdoba Centro'},
          ],
        },
      );
      final dio = _dio(adapter);
      await _pumpPage(
        tester,
        dio,
        const EffectiveFrontCrudPermission(canRead: true),
      );

      expect(
        adapter.requests.map((request) => request.path),
        contains('/traspasos-almacenes/catalogos/sucursales'),
      );
      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();
      expect(find.text('DF14 - Córdoba Centro'), findsOneWidget);
      dio.close(force: true);
    },
  );

  test('JRQ lookups use this Front and fetch all catalog pages', () async {
    final adapter = _RecordingAdapter(
      responses: {
        '/jrq/JRQ_DEPA': const {
          'items': [
            {'DEPA': 3, 'DES': 'TALLER'},
          ],
          'total': 1,
          'page': 1,
          'pageSize': 50,
        },
      },
    );
    final dio = _dio(adapter);
    final result = await TraspasosJrqApi(dio).fetchDepa();

    expect(result, hasLength(1));
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.path, '/jrq/JRQ_DEPA');
    expect(adapter.requests.single.queryParameters['front'], 'DAT_JAA_TRAS');
    expect(adapter.requests.single.queryParameters['page'], 1);
    dio.close(force: true);
  });

  testWidgets('T001 fija filtro TALLER/INSUMOS y consulta con esa jerarquía', (
    tester,
  ) async {
    final adapter = _RecordingAdapter(
      responses: {
        '/jrq/JRQ_DEPA': const {
          'items': [
            {'DEPA': 3, 'DDEPA': 'TALLER'},
            {'DEPA': 4, 'DDEPA': 'OTRO'},
          ],
          'total': 2,
          'page': 1,
          'pageSize': 50,
        },
        '/jrq/JRQ_SUBD': const {
          'items': [
            {'DEPA': 3, 'SUBD': 302, 'DSUBD': 'INSUMOS'},
          ],
          'total': 1,
          'page': 1,
          'pageSize': 50,
        },
        '/jrq/JRQ_CLAS': const {
          'items': [],
          'total': 0,
          'page': 1,
          'pageSize': 50,
        },
        '/datart/consulta/DAT_JAA_TRAS': const {
          'items': [],
          'total': 0,
          'page': 1,
          'limit': 25,
        },
      },
    );
    final dio = _dio(adapter);
    addTearDown(() => dio.close(force: true));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1920, 1080);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 1600,
                height: 850,
                child: TraspasoArticulosPickerDialog(
                  sucursal: 'DF01',
                  soloInsumosTaller: true,
                  onAdd: (_) async {},
                  onCancel: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final hierarchy = tester
        .widgetList<DropdownButtonFormField<double?>>(
          find.byType(DropdownButtonFormField<double?>),
        )
        .toList();
    final depa = hierarchy.singleWhere(
      (field) => field.decoration.labelText == 'DEPA',
    );
    final subd = hierarchy.singleWhere(
      (field) => field.decoration.labelText == 'SUBD',
    );
    expect(depa.initialValue, 3);
    expect(subd.initialValue, 302);
    expect(depa.onChanged, isNull);
    expect(subd.onChanged, isNull);

    final subdRequest = adapter.requests.singleWhere(
      (request) => request.path == '/jrq/JRQ_SUBD',
    );
    expect(subdRequest.queryParameters['front'], 'DAT_JAA_TRAS');
    expect(subdRequest.queryParameters['parent'], 3);
    final articleRequest = adapter.requests.singleWhere(
      (request) => request.path == '/datart/consulta/DAT_JAA_TRAS',
    );
    expect(articleRequest.queryParameters['suc'], 'DF01');
    expect(articleRequest.queryParameters['depa'], 3);
    expect(articleRequest.queryParameters['subd'], 302);
    expect(tester.takeException(), isNull);
  });
}

TraspasosAlmacenesApi _api(
  _RecordingAdapter adapter,
  EffectiveFrontCrudPermission permission,
) => TraspasosAlmacenesApi(
  _dio(adapter),
  permissionReader: () async => permission,
);

Future<void> _pumpPage(
  WidgetTester tester,
  Dio dio,
  EffectiveFrontCrudPermission permission,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1920, 1080);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(dio),
        traspasosAlmacenesCrudPermissionProvider.overrideWith(
          (ref) async => permission,
        ),
      ],
      child: const MaterialApp(home: TraspasosAlmacenesPage()),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Dio _dio(_RecordingAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://traspasos.test'))
      ..httpClientAdapter = adapter;

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter({this.responses = const {}});

  final Map<String, Object> responses;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final payload = responses[options.path];
    if (payload == null) {
      throw StateError('Unexpected request: ${options.method} ${options.path}');
    }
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
