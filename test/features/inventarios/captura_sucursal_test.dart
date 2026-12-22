import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/inventarios/captura/captura_api.dart';
import 'package:ioe_app/features/modulos/inventarios/captura/captura_models.dart';
import 'package:ioe_app/features/modulos/inventarios/captura/captura_page.dart';
import 'package:ioe_app/features/modulos/inventarios/captura/captura_providers.dart';
import 'package:ioe_app/features/modulos/inventarios/captura/detalle_captura_page.dart';

void main() {
  test('lecturas de capturas no llaman API sin permiso R', () async {
    final requests = <String>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options.path);
          handler.resolve(
            Response(
              requestOptions: options,
              data: <dynamic>[],
              statusCode: 200,
            ),
          );
        },
      ),
    );
    final queries = <EffectiveFrontCrudQuery>[];
    final container = ProviderContainer(
      overrides: [
        capturaApiProvider.overrideWith((ref) => CapturaApi(dio)),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          queries.add(query);
          return const EffectiveFrontCrudPermission();
        }),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(conteosDisponiblesProvider.future),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      container.read(
        capturasListProvider(
          const CapturaListQuery(cont: 'C1', suc: 'DF01'),
        ).future,
      ),
      throwsA(isA<StateError>()),
    );

    expect(requests, isEmpty);
    expect(queries, isNotEmpty);
    expect(
      queries.every(
        (query) =>
            query.frontCode == 'DAT_CONT_CAPTURA' &&
            query.backendCode == 'capturas',
      ),
      isTrue,
    );
  });

  test(
    'el mismo conteo en dos sucursales mantiene identidades y cachés distintas',
    () {
      final df01 = capturaKey('C1', 'DF01');
      final df02 = capturaKey('C1', 'DF02');
      expect(df01, isNot(df02));
      expect(capturaParts(df01), ['C1', 'DF01']);
      expect(capturaParts(df02), ['C1', 'DF02']);
      const first = CapturaListQuery(cont: 'C1', suc: 'DF01');
      const second = CapturaListQuery(cont: 'C1', suc: 'DF02');
      expect(first, isNot(second));
      expect(first.copyWith(page: 2).suc, 'DF01');
    },
  );
  test('API envía sucursal seleccionada en POST y GET', () async {
    final dio = Dio();
    final requests = <RequestOptions>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              data: options.method == 'POST'
                  ? <String, dynamic>{}
                  : <String, dynamic>{'items': <dynamic>[]},
              statusCode: 200,
            ),
          );
        },
      ),
    );
    final api = CapturaApi(dio);
    await api.registrarCaptura(
      cont: 'C1',
      suc: 'DF02',
      almacen: '001',
      upc: '123',
      cantidad: 1,
      capturaUuid: 'test',
    );
    await api.listarCapturas(cont: 'C1', suc: 'DF02');
    expect((requests[0].data as Map)['suc'], 'DF02');
    expect(requests[1].queryParameters['suc'], 'DF02');
  });
  testWidgets('detalle no consulta otro conteo si selección fue retirada', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        conteosDisponiblesProvider.overrideWith(
          (ref) async => [
            const ConteoDisponible(tokenreg: 'T2', cont: 'C2', suc: 'DF02'),
          ],
        ),
        capturaSelectedContProvider.overrideWith(
          (ref) => capturaKey('C1', 'DF01'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DetalleCapturaPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Selecciona un conteo para ver sus capturas.'),
      findsOneWidget,
    );
    expect(find.textContaining('C2 · DF02'), findsNothing);
    await tester.pump();
    expect(
      find.text('Selecciona un conteo para ver sus capturas.'),
      findsOneWidget,
    );
  });
  testWidgets('selector distingue mismo CONT en dos sucursales', (
    tester,
  ) async {
    var includeSecond = true;
    final container = ProviderContainer(
      overrides: [
        conteosDisponiblesProvider.overrideWith(
          (ref) async => [
            const ConteoDisponible(tokenreg: 'T1', cont: 'C1', suc: 'DF01'),
            if (includeSecond)
              const ConteoDisponible(tokenreg: 'T2', cont: 'C1', suc: 'DF02'),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CapturaInventarioPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('C1 · DF02').last);
    await tester.pumpAndSettle();
    expect(
      container.read(capturaSelectedContProvider),
      capturaKey('C1', 'DF02'),
    );
    final detail = find.widgetWithIcon(IconButton, Icons.list_alt);
    expect(tester.widget<IconButton>(detail).onPressed, isNotNull);
    includeSecond = false;
    container.invalidate(conteosDisponiblesProvider);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(detail).onPressed, isNull);
    expect(container.read(capturaSelectedContProvider), isNull);
    expect(find.textContaining('C1 · DF02'), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('C1 · DF01').last);
    await tester.pumpAndSettle();
    expect(container.read(capturaSelectedContProvider), capturaKey('C1', 'DF01'));
    expect(tester.widget<IconButton>(detail).onPressed, isNotNull);
  });
  testWidgets('navegación a detalle consulta sucursal elegida', (tester) async {
    final seen = <CapturaListQuery>[];
    final container = ProviderContainer(
      overrides: [
        conteosDisponiblesProvider.overrideWith(
          (ref) async => [
            const ConteoDisponible(tokenreg: 'T1', cont: 'C1', suc: 'DF01'),
            const ConteoDisponible(tokenreg: 'T2', cont: 'C1', suc: 'DF02'),
          ],
        ),
        capturasListProvider.overrideWith((ref, query) async {
          seen.add(query);
          return CapturaListResponse(
            data: const [],
            page: 1,
            limit: 50,
            total: 0,
            totalPages: 1,
            cont: query.cont,
            suc: query.suc,
            sumCant: 0,
          );
        }),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/inventarios/captura',
      routes: [
        GoRoute(
          path: '/inventarios/captura',
          builder: (_, _) => const CapturaInventarioPage(),
        ),
        GoRoute(
          path: '/inventarios/captura/detalle',
          builder: (_, _) => const DetalleCapturaPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('C1 · DF02').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Detalle captura'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle captura'), findsOneWidget);
    expect(seen, isNotEmpty);
    expect(
      seen.every((query) => query.cont == 'C1' && query.suc == 'DF02'),
      isTrue,
    );
  });
  testWidgets('ruta legacy ambigua no consulta sucursal arbitraria', (
    tester,
  ) async {
    final seen = <CapturaListQuery>[];
    final container = ProviderContainer(
      overrides: [
        conteosDisponiblesProvider.overrideWith(
          (ref) async => [
            const ConteoDisponible(tokenreg: 'T1', cont: 'C1', suc: 'DF01'),
            const ConteoDisponible(tokenreg: 'T2', cont: 'C1', suc: 'DF02'),
          ],
        ),
        capturasListProvider.overrideWith((ref, query) async {
          seen.add(query);
          return CapturaListResponse(
            data: const [],
            page: 1,
            limit: 50,
            total: 0,
            totalPages: 1,
            cont: query.cont,
            suc: query.suc,
            sumCant: 0,
          );
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DetalleCapturaPage(cont: 'C1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(seen, isEmpty);
    expect(
      find.text('Selecciona un conteo para ver sus capturas.'),
      findsOneWidget,
    );
  });
  testWidgets('ruta legacy prevalece sobre selección anterior', (tester) async {
    final seen = <CapturaListQuery>[];
    final container = ProviderContainer(
      overrides: [
        conteosDisponiblesProvider.overrideWith(
          (ref) async => [
            const ConteoDisponible(tokenreg: 'T1', cont: 'C1', suc: 'DF01'),
            const ConteoDisponible(tokenreg: 'T2', cont: 'C2', suc: 'DF02'),
          ],
        ),
        capturaSelectedContProvider.overrideWith(
          (ref) => capturaKey('C1', 'DF01'),
        ),
        capturasListProvider.overrideWith((ref, query) async {
          seen.add(query);
          return CapturaListResponse(
            data: const [],
            page: 1,
            limit: 50,
            total: 0,
            totalPages: 1,
            cont: query.cont,
            suc: query.suc,
            sumCant: 0,
          );
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DetalleCapturaPage(cont: 'C2')),
      ),
    );
    await tester.pumpAndSettle();
    expect(seen, isNotEmpty);
    expect(
      seen.every((query) => query.cont == 'C2' && query.suc == 'DF02'),
      isTrue,
    );
  });
}
