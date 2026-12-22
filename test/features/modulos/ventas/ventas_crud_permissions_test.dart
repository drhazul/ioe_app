import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_api.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_providers.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_proyeccion_page.dart';

void main() {
  test('Ventas usa la pareja CRUD MOD_VENTAS/MOD_VENTAS', () {
    expect(
      ventasCrudQuery,
      const EffectiveFrontCrudQuery(
        frontCode: 'MOD_VENTAS',
        backendCode: 'MOD_VENTAS',
      ),
    );
  });

  test('sin R bloquea provider antes de llamar HTTP', () async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    final container = ProviderContainer(
      overrides: [
        ventasApiProvider.overrideWithValue(VentasApi(dio)),
        ventasCrudPermissionProvider.overrideWith(
          (ref) async => const EffectiveFrontCrudPermission(),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));

    await expectLater(
      container.read(ventasSucursalesProvider.future),
      throwsStateError,
    );

    expect(requests, isEmpty);
  });

  test('con R el provider consulta sucursales autorizadas por API', () async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    final container = ProviderContainer(
      overrides: [
        ventasApiProvider.overrideWithValue(VentasApi(dio)),
        ventasCrudPermissionProvider.overrideWith(
          (ref) async => const EffectiveFrontCrudPermission(canRead: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));

    expect(await container.read(ventasSucursalesProvider.future), ['DF01']);
    expect(requests, hasLength(1));
    expect(requests.single.path, '/ventas/sucursales');
  });

  test('save exige R+C+U antes de enviar PUT', () async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    final api = VentasApi(dio);
    addTearDown(() => dio.close(force: true));

    await expectLater(
      saveVentasProjectionConfig(
        permissionFuture: Future.value(
          const EffectiveFrontCrudPermission(canRead: true),
        ),
        api: api,
        anioObjetivo: 2027,
        conservador: 0.05,
        base: 0.10,
        optimista: 0.15,
      ),
      throwsStateError,
    );
    expect(requests, isEmpty);

    await saveVentasProjectionConfig(
      permissionFuture: Future.value(
        const EffectiveFrontCrudPermission(
          canRead: true,
          canCreate: true,
          canUpdate: true,
        ),
      ),
      api: api,
      anioObjetivo: 2027,
      suc: 'DF01',
      conservador: 0.05,
      base: 0.10,
      optimista: 0.15,
    );

    expect(requests, hasLength(1));
    expect(requests.single.method, 'PUT');
    expect(requests.single.path, '/ventas/proyeccion/configuracion');
    expect(requests.single.data['suc'], 'DF01');
  });

  test('R+U sin C no envía PUT', () async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    addTearDown(() => dio.close(force: true));
    await expectLater(
      saveVentasProjectionConfig(
        permissionFuture: Future.value(
          const EffectiveFrontCrudPermission(canRead: true, canUpdate: true),
        ),
        api: VentasApi(dio),
        anioObjetivo: 2027,
        conservador: 0.05,
        base: 0.1,
        optimista: 0.15,
      ),
      throwsStateError,
    );
    expect(requests, isEmpty);
  });

  testWidgets('revocar R oculta proyección cargada', (tester) async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    var allowed = true;
    final container = ProviderContainer(
      overrides: [
        ventasApiProvider.overrideWithValue(VentasApi(dio)),
        ventasCrudPermissionProvider.overrideWith(
          (ref) async => EffectiveFrontCrudPermission(
            canRead: allowed,
            canCreate: allowed,
            canUpdate: allowed,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: VentasProyeccionPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Guardar porcentajes'), findsOneWidget);
    allowed = false;
    container.invalidate(ventasCrudPermissionProvider);
    await tester.pumpAndSettle();
    expect(find.text('Guardar porcentajes'), findsNothing);
    expect(find.text('Sin permiso de lectura para ventas.'), findsOneWidget);
  });

  testWidgets('sin U oculta guardado aunque API habilite porcentajes', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    addTearDown(() => dio.close(force: true));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ventasApiProvider.overrideWithValue(VentasApi(dio)),
          ventasCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(home: VentasProyeccionPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Sin permiso para actualizar porcentajes'),
      findsOneWidget,
    );
    expect(find.text('Guardar porcentajes'), findsNothing);
    expect(requests.map((request) => request.method), ['GET']);
  });

  testWidgets('con R+C+U conserva el guardado permitido por negocio', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final dio = _dio(requests);
    addTearDown(() => dio.close(force: true));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ventasApiProvider.overrideWithValue(VentasApi(dio)),
          ventasCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canRead: true,
              canCreate: true,
              canUpdate: true,
            ),
          ),
        ],
        child: const MaterialApp(home: VentasProyeccionPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Guardar porcentajes'), findsOneWidget);
    await tester.tap(find.text('Guardar porcentajes'));
    await tester.pumpAndSettle();

    expect(
      requests.map((request) => '${request.method} ${request.path}'),
      contains('PUT /ventas/proyeccion/configuracion'),
    );
  });
}

Dio _dio(List<RequestOptions> requests) {
  final dio = Dio(BaseOptions(baseUrl: 'https://ventas.test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options);
        final data = switch (options.path) {
          '/ventas/sucursales' => [
            {'suc': 'DF01'},
          ],
          '/ventas/proyeccion' => _projectionResponse,
          _ => {'ok': true},
        };
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: data,
          ),
        );
      },
    ),
  );
  return dio;
}

const _projectionResponse = <String, dynamic>{
  'filtros': {'anioObjetivo': 2027, 'suc': ''},
  'permisos': {'puedeModificarPorcentajes': true},
  'configuracionPorcentajes': {
    'conservador': 0.05,
    'base': 0.10,
    'optimista': 0.15,
  },
  'sucursales': <Object>[],
  'meses': <Object>[],
  'historico': <Object>[],
  'desempenoSucursales': <Object>[],
};
