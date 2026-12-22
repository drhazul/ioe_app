import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/facturacion_routes.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/home/home_models.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/cfdi_correo_page.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/cfdi_quadrum_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/complemento_pago_dialog.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/facturacion_quadrum_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/facturacion_quadrum_api.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/facturacion_quadrum_page.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/nota_credito_dialog.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/quadrum_folio_acciones.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('QUADRUM and correo permissions use expected Front/Backend pairs', () {
    expect(cfdiQuadrumCrudQuery.frontCode, 'FACTURA_QUADRUM');
    expect(cfdiQuadrumCrudQuery.backendCode, 'cfdi');
    expect(cfdiCorreoCrudQuery.frontCode, 'FACTURA_QUADRUM');
    expect(cfdiCorreoCrudQuery.backendCode, 'cfdi_correo');
    expect(facturacionSharedCrudQuery.frontCode, 'FACTURA');
    expect(facturacionSharedCrudQuery.backendCode, 'facturacion');
    expect(facturacionViewCrudQuery.frontCode, 'FACTURA_VIEW');
    expect(facturacionViewCrudQuery.backendCode, 'facturacion');
  });

  test('records route requires active FACTURA_VIEW front module', () {
    const facturaView = HomeModule(
      codigo: 'FACTURA_VIEW',
      nombre: 'Registros facturados',
      depto: 'VENTAS',
      activo: true,
    );
    const facturaQuadrum = HomeModule(
      codigo: 'FACTURA_QUADRUM',
      nombre: 'Facturación QUADRUM',
      depto: 'VENTAS',
      activo: true,
    );

    expect(
      hasFacturacionRouteAccess('/facturacion-view', [facturaView]),
      isTrue,
    );
    expect(
      hasFacturacionRouteAccess('/facturacion-view', [facturaQuadrum]),
      isFalse,
    );
  });

  testWidgets('QUADRUM hides records navigation without effective read', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = _quadrumPageContainer(
      roleId: 12,
      sharedPermission: const EffectiveFrontCrudPermission(canRead: true),
      viewPermission: const EffectiveFrontCrudPermission(),
      sharedRequests: <String>[],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: FacturacionQuadrumPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('REGISTROS FACTURADOS'), findsNothing);
  });

  testWidgets('admin with effective total can open records route', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = _quadrumPageContainer(
      roleId: 0,
      sharedPermission: const EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
        canUpdate: true,
        canDelete: true,
      ),
      viewPermission: const EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
        canUpdate: true,
        canDelete: true,
        accesoTotal: true,
      ),
      sharedRequests: <String>[],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/facturacion/pruebas',
      routes: [
        GoRoute(
          path: '/facturacion/pruebas',
          builder: (context, state) => const FacturacionQuadrumPage(),
        ),
        GoRoute(
          path: '/facturacion-view',
          builder: (context, state) =>
              const Scaffold(body: Text('RUTA REGISTROS FACTURADOS')),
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

    await tester.tap(find.text('REGISTROS FACTURADOS'));
    await tester.pumpAndSettle();
    expect(find.text('RUTA REGISTROS FACTURADOS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'FACTURA_VIEW navigation stays visible with retry during permission error',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var permissionAttempts = 0;
      final container = ProviderContainer(
        overrides: [
          storageProvider.overrideWithValue(_PendingStorage()),
          authControllerProvider.overrideWith((ref) => _Auth(ref, roleId: 12)),
          cfdiQuadrumCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          cfdiCorreoCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(),
          ),
          facturacionSharedCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          facturacionViewCrudPermissionProvider.overrideWith((ref) async {
            permissionAttempts++;
            throw StateError('permiso no disponible');
          }),
          facturacionApiProvider.overrideWithValue(
            FacturacionApi(_validationApi(<String>[])),
          ),
          facturasPendientesProvider.overrideWith(
            (ref) async => const FacturacionPendientesPage(
              data: [
                {'IDFOL': 'U-1', 'ESTATUS': 'PENDIENTE'},
              ],
              total: 1,
              page: 1,
              pageSize: 150,
              totalPages: 1,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: FacturacionQuadrumPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('REGISTROS FACTURADOS'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'REGISTROS FACTURADOS'),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.byTooltip('Reintentar acceso a registros facturados'),
        findsOneWidget,
      );
      expect(permissionAttempts, 1);
      await tester.tap(
        find.byTooltip('Reintentar acceso a registros facturados'),
      );
      await tester.pumpAndSettle();
      expect(permissionAttempts, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'QUADRUM gates shared FACTURA actions per CRUD flag, keeping R validation',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sharedRequests = <String>[];
      final container = _quadrumPageContainer(
        roleId: 2,
        sharedPermission: const EffectiveFrontCrudPermission(canRead: true),
        sharedRequests: sharedRequests,
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: FacturacionQuadrumPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'UNIFICAR'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'REVERSAR UNIFICACIÓN'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Validar'),
            )
            .onPressed,
        isNotNull,
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Validar'));
      await tester.pumpAndSettle();
      expect(sharedRequests, ['GET /facturacion/U-1/validar']);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'EDITAR'),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('admin effective total keeps shared FACTURA actions available', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sharedRequests = <String>[];
    final container = _quadrumPageContainer(
      roleId: 0,
      sharedPermission: const EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
        canUpdate: true,
        canDelete: true,
      ),
      sharedRequests: sharedRequests,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: FacturacionQuadrumPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'UNIFICAR'))
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'REVERSAR UNIFICACIÓN'),
          )
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Validar'),
          )
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'Validar'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'EDITAR'))
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  test('solo rutas pendientes marcan vista QUADRUM', () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              data: <String, dynamic>{},
              statusCode: 200,
            ),
          );
        },
      ),
    );
    final api = FacturacionApi(dio);

    await api.fetchPendientes(page: 1, pageSize: 10);
    await api.validarIdFolsPendientes(['FOL-1']);
    await api.fetchPendientesByIdFols(['FOL-1']);
    await api.validar('FOL-1');

    expect(requests.map((request) => request.path), [
      '/facturacion/pendientes',
      '/facturacion/pendientes/validar-idfols',
      '/facturacion/pendientes/idfols',
      '/facturacion/FOL-1/validar',
    ]);
    for (final request in requests.take(3)) {
      expect(request.headers['x-ioe-vista'], 'quadrum');
    }
    expect(requests.last.headers['x-ioe-vista'], isNull);
  });

  testWidgets('correo without R makes no config or history requests', (
    tester,
  ) async {
    final requests = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cfdiCorreoCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(),
          ),
          dioProvider.overrideWithValue(_correoApi(requests)),
        ],
        child: const MaterialApp(home: CfdiCorreoPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(requests, isEmpty);
    expect(
      find.text('No tienes permiso de lectura para el correo QUADRUM.'),
      findsOneWidget,
    );
  });

  testWidgets('correo with R but without U only reads and disables changes', (
    tester,
  ) async {
    final requests = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cfdiCorreoCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          dioProvider.overrideWithValue(_correoApi(requests)),
        ],
        child: const MaterialApp(home: CfdiCorreoPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(requests, [
      'GET /cfdi/correo/configuracion',
      'GET /cfdi/correo/envios',
    ]);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Volver a conectar'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Enviar prueba'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Reintentar'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'QUADRUM R permits simulation but blocks emit and cancel without C/U',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cfdiQuadrumCrudPermissionProvider.overrideWith(
              (ref) async => const EffectiveFrontCrudPermission(canRead: true),
            ),
            csdEstadosPorFolioProvider.overrideWith((ref, _) async => const {}),
            cfdiEstadoProvider.overrideWith(
              (ref) async => {
                'pac': {'ambiente': 'PRUEBAS'},
              },
            ),
            cfdiMotivosCancelacionProvider.overrideWith((ref) async => []),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => mostrarAccionesQuadrum(context, {
                    'IDFOL': 'FOL-1',
                    'RFCEMISOR': 'AAA010101AAA',
                    'CFDI_UUID': '8c68b51d-76ad-49ce-a8a0-4fc744013d83',
                    'CFDI_PAC': 'QUADRUM',
                    'CFDI_STATUS': 'TIMBRADO',
                    'IMPT': 100,
                  }),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Simular (no guarda nada)'),
            )
            .onPressed,
        isNotNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Timbrar con Quadrum'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Cancelar CFDI'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'QUADRUM R+C+U allows emit and cancellation for matching RFC CSD',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cfdiQuadrumCrudPermissionProvider.overrideWith(
              (ref) async => const EffectiveFrontCrudPermission(
                canRead: true,
                canCreate: true,
                canUpdate: true,
              ),
            ),
            csdEstadosPorFolioProvider.overrideWith(
              (ref, _) async => const {
                'FOL-1': CsdFolioEstado(
                  idFol: 'FOL-1',
                  tieneCsd: true,
                  noCertificado: '100000000000000001',
                ),
              },
            ),
            cfdiEstadoProvider.overrideWith(
              (ref) async => {
                'pac': {'ambiente': 'PRODUCCION'},
              },
            ),
            cfdiMotivosCancelacionProvider.overrideWith((ref) async => []),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => mostrarAccionesQuadrum(context, {
                    'IDFOL': 'FOL-1',
                    'RFCEMISOR': 'AAA010101AAA',
                    'RFCRECEPTOR': 'BBB010101BBB',
                    'CFDI_UUID': '8c68b51d-76ad-49ce-a8a0-4fc744013d83',
                    'CFDI_PAC': 'QUADRUM',
                    'CFDI_STATUS': 'CANCELADO',
                    'IMPT': 100,
                  }),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Timbrar con Quadrum'),
            )
            .onPressed,
        isNotNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Cancelar CFDI'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('nota con R simula, pero exige C para emitir', (tester) async {
    final requests = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cfdiQuadrumCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          dioProvider.overrideWithValue(_cfdiApi(requests)),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    mostrarNotaCredito(context, {'IDFOL': 'FOL-1'}),
                child: const Text('Abrir nota'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir nota'));
    await tester.pumpAndSettle();

    expect(requests, ['/cfdi/nota-credito/FOL-1/conceptos']);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Simular (no guarda nada)'),
          )
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Emitir nota de crédito'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('complemento con R simula, pero exige C para emitir', (
    tester,
  ) async {
    final requests = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cfdiQuadrumCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          dioProvider.overrideWithValue(_cfdiApi(requests)),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    mostrarComplementoPago(context, {'IDFOL': 'FOL-1'}),
                child: const Text('Abrir complemento'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir complemento'));
    await tester.pumpAndSettle();

    expect(requests, ['/cfdi/complemento-pago/FOL-1']);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Simular (no guarda nada)'),
          )
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Emitir complemento'),
          )
          .onPressed,
      isNull,
    );
  });
}

ProviderContainer _quadrumPageContainer({
  required int roleId,
  required EffectiveFrontCrudPermission sharedPermission,
  required List<String> sharedRequests,
  EffectiveFrontCrudPermission viewPermission =
      const EffectiveFrontCrudPermission(),
}) => ProviderContainer(
  overrides: [
    storageProvider.overrideWithValue(_PendingStorage()),
    authControllerProvider.overrideWith((ref) => _Auth(ref, roleId: roleId)),
    cfdiQuadrumCrudPermissionProvider.overrideWith(
      (ref) async => const EffectiveFrontCrudPermission(canRead: true),
    ),
    cfdiCorreoCrudPermissionProvider.overrideWith(
      (ref) async => const EffectiveFrontCrudPermission(),
    ),
    facturacionViewCrudPermissionProvider.overrideWith(
      (ref) async => viewPermission,
    ),
    facturacionSharedCrudPermissionProvider.overrideWith(
      (ref) async => sharedPermission,
    ),
    facturacionApiProvider.overrideWithValue(
      FacturacionApi(_validationApi(sharedRequests)),
    ),
    facturasPendientesProvider.overrideWith(
      (ref) async => const FacturacionPendientesPage(
        data: [
          {'IDFOL': 'U-1', 'ESTATUS': 'PENDIENTE', 'GRUPMASI': 'U-1'},
          {'IDFOL': 'FOL-2', 'ESTATUS': 'PENDIENTE'},
          {'IDFOL': 'FOL-3', 'ESTATUS': 'PENDIENTE'},
        ],
        total: 3,
        page: 1,
        pageSize: 150,
        totalPages: 1,
      ),
    ),
    selectedFacturaIdFolProvider.overrideWith((ref) => 'U-1'),
    selectedFacturasUnificacionProvider.overrideWith(
      (ref) => <String>{'FOL-2', 'FOL-3'},
    ),
  ],
);

class _PendingStorage extends Storage {
  @override
  Future<DateTime?> getLastActivityAt() => Completer<DateTime?>().future;
}

class _Auth extends AuthController {
  _Auth(super.ref, {required int roleId}) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      userId: 1,
      username: 'TEST',
      suc: 'DF01',
      roleId: roleId,
      mustChangePassword: false,
    );
  }

  @override
  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) =>
      Completer<String?>().future;
}

Dio _validationApi(List<String> requests) {
  final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add('${options.method} ${options.path}');
        handler.resolve(
          Response(
            requestOptions: options,
            data: <String, dynamic>{
              'validaciones': <String, dynamic>{},
              'totalesDetalle': <String, dynamic>{},
              'totales': <String, dynamic>{},
              'detalleArticulos': <Map<String, dynamic>>[],
              'cliente': <String, dynamic>{'IDC': 1},
              'header': <String, dynamic>{},
              'sucursal': <String, dynamic>{},
            },
            statusCode: 200,
          ),
        );
      },
    ),
  );
  return dio;
}

Dio _correoApi(List<String> requests) {
  final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add('${options.method} ${options.path}');
        final data = options.path.endsWith('/configuracion')
            ? <String, dynamic>{
                'conectado': true,
                'automatico': false,
                'nombreRemitente': 'Facturación IOE',
              }
            : <Map<String, dynamic>>[
                {
                  'id': 1,
                  'idFol': 'FOL-1',
                  'estado': 'REINTENTABLE',
                  'intentos': 1,
                },
              ];
        handler.resolve(
          Response(requestOptions: options, data: data, statusCode: 200),
        );
      },
    ),
  );
  return dio;
}

Dio _cfdiApi(List<String> requests) {
  final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options.path);
        final data = options.path.contains('/nota-credito/')
            ? <String, dynamic>{'conceptos': []}
            : <String, dynamic>{
                'serieFolio': 'FOL-1',
                'uuid': '8c68b51d-76ad-49ce-a8a0-4fc744013d83',
                'total': 100,
                'pagado': 25,
                'saldo': 75,
                'siguienteParcialidad': 2,
                'pagos': [],
              };
        handler.resolve(
          Response(requestOptions: options, data: data, statusCode: 200),
        );
      },
    ),
  );
  return dio;
}
