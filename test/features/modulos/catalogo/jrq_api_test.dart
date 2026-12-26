import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/catalogo/jerarquias/jrq_api.dart';
import 'package:ioe_app/features/modulos/catalogo/jerarquias/jrq_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_providers.dart';

void main() {
  group('JRQ definitions', () {
    test('contains six tables and parent links follow hierarchy', () {
      expect(jrqTables.map((table) => table.name), [
        'JRQ_DEPA',
        'JRQ_SUBD',
        'JRQ_CLAS',
        'JRQ_SCLA',
        'JRQ_SCLA2',
        'JRQ_GUIA',
      ]);
      expect(jrqTables.map((table) => table.parentColumn), [
        null,
        'DEPA',
        'SUBD',
        'CLAS',
        'SCLA',
        'SCLA2',
      ]);
    });
  });

  group('JrqApi', () {
    late _JrqTestAdapter adapter;
    late Dio dio;
    late JrqApi api;

    setUp(() {
      adapter = _JrqTestAdapter();
      dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
        ..httpClientAdapter = adapter;
      api = JrqApi(dio, front: 'DAT_JAA_CAT');
    });

    tearDown(() => dio.close(force: true));

    test('fetches page with search and parent filters', () async {
      final result = await api.fetchTable(
        jrqTables[1],
        page: 3,
        search: 'norte',
        parent: '1.5',
      );

      expect(adapter.requests.single.path, '/jrq/jrq_subd');
      expect(adapter.requests.single.queryParameters, {
        'front': 'DAT_JAA_CAT',
        'page': 3,
        'search': 'norte',
        'parent': '1.5',
      });
      expect(result.total, 51);
      expect(result.page, 3);
      expect(result.pageSize, 50);
      expect(result.items.single['SUBD'], 4);
    });

    test('previews sheet and applies it with preview token', () async {
      final preview = await api.preview(
        table: jrqTables.first,
        bytes: [1, 2, 3],
        filename: 'jrq.xlsx',
      );
      final previewRequest = adapter.requests.last;
      expect(previewRequest.path, '/jrq/jrq_depa/preview');
      expect(previewRequest.data, isA<FormData>());
      expect(
        previewRequest.data.fields.any((entry) => entry.key == 'token'),
        false,
      );
      expect(preview.rows.single.accion, 'actualizacion');
      expect(preview.token, 'preview-abc');
      expect(preview.hasErrors, isFalse);

      final applied = await api.apply(
        table: jrqTables.first,
        bytes: [1, 2, 3],
        filename: 'jrq.xlsx',
        token: preview.token!,
      );
      final applyRequest = adapter.requests.last;
      expect(applyRequest.path, '/jrq/jrq_depa/aplicar');
      expect(
        applyRequest.data.fields.any(
          (entry) => entry.key == 'token' && entry.value == 'preview-abc',
        ),
        isTrue,
      );
      expect(applied.aplicado, isTrue);
    });

    test('downloads server workbook as bytes', () async {
      final bytes = await api.download('/jrq/plantilla');
      expect(bytes, Uint8List.fromList([80, 75, 3, 4]));
      expect(adapter.requests.single.path, '/jrq/plantilla');
      expect(adapter.requests.single.queryParameters, {'front': 'DAT_JAA_CAT'});
    });
  });

  test('keeps lookup cache isolated by Front and clears it', () {
    final cache = JrqCache();
    final catalog = [JrqDepaModel(depa: 1, ddepa: 'catalogo')];
    final receiving = [JrqDepaModel(depa: 1, ddepa: 'recepciones')];
    final catalogSubd = [JrqSubdModel(subd: 2, dsubd: 'catalogo', depa: 1)];
    final receivingSubd = [
      JrqSubdModel(subd: 2, dsubd: 'recepciones', depa: 1),
    ];

    cache.depa['DAT_JAA_CAT'] = catalog;
    cache.depa['DAT_REC'] = receiving;
    cache.subd[('DAT_JAA_CAT', 1.0)] = catalogSubd;
    cache.subd[('DAT_REC', 1.0)] = receivingSubd;

    expect(cache.depa['DAT_JAA_CAT'], same(catalog));
    expect(cache.depa['DAT_REC'], same(receiving));
    expect(cache.subd[('DAT_JAA_CAT', 1.0)], same(catalogSubd));
    expect(cache.subd[('DAT_REC', 1.0)], same(receivingSubd));

    cache.clear();
    expect(cache.depa, isEmpty);
    expect(cache.subd, isEmpty);
    expect(cache.clas, isEmpty);
    expect(cache.scla, isEmpty);
    expect(cache.scla2, isEmpty);
    expect(cache.guia, isEmpty);
  });

  testWidgets('does not query JRQ tables without read permission', (
    tester,
  ) async {
    final adapter = _JrqTestAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
      ..httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_CAT',
              backendCode: 'jrq',
            ),
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: false),
          ),
        ],
        child: const MaterialApp(home: JrqPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para jerarquías JRQ.'),
      findsOneWidget,
    );
    expect(
      adapter.requests.where((request) => request.path.startsWith('/jrq/')),
      isEmpty,
    );
    dio.close(force: true);
  });

  testWidgets('R-only users can preview but cannot apply create or update', (
    tester,
  ) async {
    FilePicker.platform = _JrqFilePicker();

    for (final action in ['alta', 'actualizacion']) {
      final adapter = _JrqTestAdapter(previewAction: action);
      final dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
        ..httpClientAdapter = adapter;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dioProvider.overrideWithValue(dio),
            effectiveFrontCrudPermissionProvider(
              const EffectiveFrontCrudQuery(
                frontCode: 'DAT_JAA_CAT',
                backendCode: 'jrq',
              ),
            ).overrideWith(
              (ref) async => const EffectiveFrontCrudPermission(canRead: true),
            ),
          ],
          child: const MaterialApp(home: JrqPage()),
        ),
      );
      await tester.pumpAndSettle();

      await _openJrqImport(tester);
      expect(find.text('Seleccionar Excel'), findsOneWidget);
      expect(find.text('Previsualizar'), findsOneWidget);
      await tester.ensureVisible(find.text('Seleccionar Excel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seleccionar Excel'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Previsualizar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Previsualizar'));
      await tester.pumpAndSettle();

      expect(find.text('1 filas'), findsOneWidget);
      expect(
        find.text(action == 'alta' ? '1 altas' : '1 actualizaciones'),
        findsOneWidget,
      );
      expect(find.text('0 errores'), findsOneWidget);
      expect(
        adapter.requests.where((request) => request.path.endsWith('/preview')),
        hasLength(1),
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Aplicar hoja'),
            )
            .onPressed,
        isNull,
      );
      expect(
        adapter.requests.where((request) => request.path.endsWith('/aplicar')),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      dio.close(force: true);
    }
  });

  testWidgets('renders and loads six independent panels with read permission', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);

    final adapter = _JrqTestAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
      ..httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_CAT',
              backendCode: 'jrq',
            ),
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(home: JrqPage()),
      ),
    );
    await tester.pumpAndSettle();

    final panelKeys = <String>{};
    for (var index = 0; index < jrqTables.length; index++) {
      final table = jrqTables[index];
      final title = find.text('${table.name} · ${table.label}');
      await tester.scrollUntilVisible(
        title,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(title, findsOneWidget);
      final panelKey = 'jrq-${table.name}';
      expect(find.byKey(PageStorageKey<String>(panelKey)), findsOneWidget);
      expect(panelKeys.add(panelKey), isTrue);

      if (index > 0) {
        await tester.tap(title);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(
        adapter.requests.where(
          (request) => request.path == '/jrq/${table.path}',
        ),
        hasLength(1),
      );

      await tester.tap(title);
      await tester.pumpAndSettle();
    }

    expect(panelKeys, hasLength(6));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    dio.close(force: true);
  });

  testWidgets(
    'mixed preview requires C and U and reacts to permission changes',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1000);

      FilePicker.platform = _JrqFilePicker();

      const query = EffectiveFrontCrudQuery(
        frontCode: 'DAT_JAA_CAT',
        backendCode: 'jrq',
      );
      var permission = const EffectiveFrontCrudPermission(canRead: true);
      final adapter = _JrqTestAdapter(
        previewActions: const ['alta', 'actualizacion'],
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
        ..httpClientAdapter = adapter;
      final appKey = GlobalKey<_JrqPermissionRefreshAppState>();
      addTearDown(() => dio.close(force: true));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dioProvider.overrideWithValue(dio),
            effectiveFrontCrudPermissionProvider(
              query,
            ).overrideWith((ref) async => permission),
          ],
          child: _JrqPermissionRefreshApp(key: appKey, query: query),
        ),
      );
      await tester.pumpAndSettle();
      await _openJrqImport(tester);
      await tester.ensureVisible(find.text('Seleccionar Excel'));
      await tester.tap(find.text('Seleccionar Excel'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Previsualizar'));
      await tester.tap(find.text('Previsualizar'));
      await tester.pumpAndSettle();

      expect(find.text('1 altas'), findsOneWidget);
      expect(find.text('1 actualizaciones'), findsOneWidget);
      final applyButton = find.widgetWithText(FilledButton, 'Aplicar hoja');
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNull);

      Future<void> setPermission(EffectiveFrontCrudPermission next) async {
        permission = next;
        appKey.currentState!.refreshPermission();
        await tester.pumpAndSettle();
      }

      await setPermission(
        const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
      );
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNull);

      await setPermission(
        const EffectiveFrontCrudPermission(canRead: true, canUpdate: true),
      );
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNull);

      const canApplyMixed = EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
        canUpdate: true,
      );
      await setPermission(canApplyMixed);
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNotNull);

      await setPermission(
        const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
      );
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNull);

      await setPermission(canApplyMixed);
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNotNull);
      await tester.ensureVisible(applyButton);
      await tester.tap(applyButton);
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Aplicar hoja'),
            )
            .last,
      );
      await tester.pumpAndSettle();

      expect(
        adapter.requests.where(
          (request) => request.path == '/jrq/jrq_depa/aplicar',
        ),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('renders and loads JRQ on phone and desktop widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final width in [390.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 900);
      final adapter = _JrqTestAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
        ..httpClientAdapter = adapter;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dioProvider.overrideWithValue(dio),
            effectiveFrontCrudPermissionProvider(
              const EffectiveFrontCrudQuery(
                frontCode: 'DAT_JAA_CAT',
                backendCode: 'jrq',
              ),
            ).overrideWith(
              (ref) async => const EffectiveFrontCrudPermission(canRead: true),
            ),
          ],
          child: const MaterialApp(home: JrqPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('JRQ_DEPA · Departamento'), findsOneWidget);
      expect(
        adapter.requests
            .where((request) => request.path.startsWith('/jrq/'))
            .length,
        1,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      dio.close(force: true);
    }
  });

  testWidgets('keeps table load error without retrying automatically', (
    tester,
  ) async {
    final adapter = _JrqTestAdapter()..failFirstTable = true;
    final dio = Dio(BaseOptions(baseUrl: 'https://jrq.test'))
      ..httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider(
            const EffectiveFrontCrudQuery(
              frontCode: 'DAT_JAA_CAT',
              backendCode: 'jrq',
            ),
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(home: JrqPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consulta JRQ fallida.'), findsOneWidget);
    expect(
      adapter.requests
          .where((request) => request.path == '/jrq/jrq_depa')
          .length,
      1,
    );
    expect(tester.takeException(), isNull);
    dio.close(force: true);
  });
}

Future<void> _openJrqImport(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Importar Excel'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('JRQ_DEPA · Departamento').last);
  await tester.pumpAndSettle();
}

class _JrqPermissionRefreshApp extends ConsumerStatefulWidget {
  const _JrqPermissionRefreshApp({required this.query, super.key});

  final EffectiveFrontCrudQuery query;

  @override
  ConsumerState<_JrqPermissionRefreshApp> createState() =>
      _JrqPermissionRefreshAppState();
}

class _JrqPermissionRefreshAppState
    extends ConsumerState<_JrqPermissionRefreshApp> {
  void refreshPermission() {
    ref.invalidate(effectiveFrontCrudPermissionProvider(widget.query));
  }

  @override
  Widget build(BuildContext context) => const MaterialApp(home: JrqPage());
}

class _JrqTestAdapter implements HttpClientAdapter {
  _JrqTestAdapter({this.previewAction = 'actualizacion', this.previewActions});

  final String previewAction;
  final List<String>? previewActions;
  final List<RequestOptions> requests = [];
  bool failFirstTable = false;

  List<Map<String, Object?>> _rows() {
    final actions = previewActions ?? [previewAction];
    return [
      for (var index = 0; index < actions.length; index++)
        {
          'fila': index + 2,
          'clave': index + 1,
          'accion': actions[index],
          'antes': actions[index] == 'alta'
              ? null
              : {'DEPA': index + 1, 'DDEPA': 'Norte'},
          'despues': {'DEPA': index + 1, 'DDEPA': 'Norte nuevo'},
          'error': null,
        },
    ];
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/jrq/plantilla') {
      return ResponseBody.fromBytes(
        [80, 75, 3, 4],
        200,
        headers: {
          Headers.contentTypeHeader: ['application/octet-stream'],
        },
      );
    }
    if (failFirstTable && options.path == '/jrq/jrq_depa') {
      return ResponseBody.fromString(
        jsonEncode({'message': 'Consulta JRQ fallida.'}),
        500,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final payload = options.path.endsWith('/preview')
        ? {'token': 'preview-abc', 'aplicado': false, 'rows': _rows()}
        : options.path.endsWith('/aplicar')
        ? {'token': 'preview-abc', 'aplicado': true, 'rows': _rows()}
        : {
            'items': [
              {'SUBD': 4, 'DSUBD': 'Norte', 'DEPA': 1.5},
            ],
            'total': 51,
            'page': 3,
            'pageSize': 50,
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

class _JrqFilePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(
      name: 'jrq.xlsx',
      size: 3,
      bytes: Uint8List.fromList([1, 2, 3]),
    ),
  ]);
}
