import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/merma/domain/merma_models.dart';
import 'package:ioe_app/features/modulos/merma/presentation/pages/merma_detail_page.dart';
import 'package:ioe_app/features/modulos/merma/presentation/pages/merma_gestion_page.dart';
import 'package:ioe_app/features/modulos/merma/providers/merma_catalogs_provider.dart';
import 'package:ioe_app/features/modulos/merma/providers/merma_consulta_provider.dart';
import 'package:ioe_app/features/modulos/merma/providers/merma_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('gestión conserva estados recibidos y recarga sucursales', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(3000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var scopeReads = 0;
    var permissionReads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => _Auth(ref, roleId: 2)),
          mermaContextoProvider.overrideWith(
            (ref) async => const MermaContexto(
              roleName: 'INVENTARIOS',
              isAdmin: false,
              isInventoryRole: true,
            ),
          ),
          effectiveFrontCrudPermissionProvider.overrideWith(
            (ref, query) async {
              permissionReads++;
              return EffectiveFrontCrudPermission(
                canRead: true,
                canCreate: permissionReads == 1,
              );
            },
          ),
          mermaSucursalesProvider.overrideWith((ref, vista) async {
            scopeReads++;
            return scopeReads == 1 ? ['DF14', 'DF01'] : ['DF01'];
          }),
          mermaGestionCabecerasProvider.overrideWith(
            (ref, suc) async => const [
              MermaGestionCabeceraModel(
                docmer: 'M-ABIERTO',
                fcnd: null,
                estats: 'ABIERTO',
                suc: 'DF01',
              ),
              MermaGestionCabeceraModel(
                docmer: 'M-PENDIENTE',
                fcnd: null,
                estats: 'PENDIENTE',
                suc: 'DF01',
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: MermaGestionPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DF14').last);
    await tester.pumpAndSettle();
    expect(find.text('DOCMER M-ABIERTO'), findsOneWidget);
    expect(find.text('DOCMER M-PENDIENTE'), findsOneWidget);
    expect(find.byTooltip('Nuevo archivo'), findsOneWidget);
    await tester.tap(find.byTooltip('Refrescar'));
    await tester.pumpAndSettle();
    expect(scopeReads, greaterThanOrEqualTo(2));
    expect(find.text('DF14'), findsNothing);
    expect(permissionReads, greaterThanOrEqualTo(2));
    expect(find.byTooltip('Nuevo archivo'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
    'contexto de merma usa capacidad del servidor para usuario ordinario',
    () async {
      SharedPreferences.setMockInitialValues({});
      final adapter = _RecordingAdapter();
      final dio = _dio(adapter);
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith((ref) => _Auth(ref, roleId: 2)),
          dioProvider.overrideWithValue(dio),
          storageProvider.overrideWithValue(_PendingStorage()),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(() => dio.close(force: true));
      final subscription = container.listen(mermaContextoProvider, (_, _) {});
      addTearDown(subscription.close);
      final context = await container.read(mermaContextoProvider.future);
      expect(context.roleName, 'ROL DIFERENTE');
      expect(context.isInventoryRole, isTrue);
      expect(context.isAdmin, isFalse);
      expect(adapter.requests.single.path, '/mermas/gestion/contexto');
    },
  );
  test('Mermas declara las cuatro parejas exactas Front/Backend', () {
    expect(
      mermaGestionCrudQuery,
      const EffectiveFrontCrudQuery(
        frontCode: 'DAT_JAA_MERM',
        backendCode: 'mermas',
      ),
    );
    expect(
      mermaConsultaCrudQuery,
      const EffectiveFrontCrudQuery(
        frontCode: 'DAT_CONSU_MERMA',
        backendCode: 'mermas',
      ),
    );
    expect(
      mermaAuditoriaCrudQuery,
      const EffectiveFrontCrudQuery(
        frontCode: 'DAT_AUDIT_MERMA',
        backendCode: 'mermas',
      ),
    );
    expect(
      mermaDatArtCrudQuery,
      const EffectiveFrontCrudQuery(
        frontCode: 'DAT_JAA_MERM',
        backendCode: 'datart',
      ),
    );
  });

  test('gestion sin R rechaza antes de consultar API', () async {
    final adapter = _RecordingAdapter();
    final dio = _dio(adapter);
    final queries = <EffectiveFrontCrudQuery>[];
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          queries.add(query);
          return const EffectiveFrontCrudPermission(canCreate: true);
        }),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));

    await expectLater(
      container.read(mermaGestionCabecerasProvider(null).future),
      throwsStateError,
    );

    expect(queries, [mermaGestionCrudQuery]);
    expect(adapter.requests, isEmpty);
  });

  test('consulta y sucursales de auditoría usan sus Front exactos', () async {
    final adapter = _RecordingAdapter();
    final dio = _dio(adapter);
    final queries = <EffectiveFrontCrudQuery>[];
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          queries.add(query);
          return const EffectiveFrontCrudPermission(canRead: true);
        }),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));

    await container.read(
      mermaConsultaProvider(const MermaConsultaFilters(docmer: 'M-1')).future,
    );
    final sucursales = await container.read(
      mermaSucursalesProvider('auditoria').future,
    );

    expect(sucursales, ['DF14']);
    expect(queries, [mermaConsultaCrudQuery, mermaAuditoriaCrudQuery]);
    expect(adapter.requests.map((request) => request.path), [
      '/mermas/consulta',
      '/mermas/catalogos/sucursales',
    ]);
    expect(adapter.requests.last.queryParameters, {'vista': 'auditoria'});
  });

  test(
    'run operation denies before callback and permits matching flags',
    () async {
      var called = false;
      await expectLater(
        runMermaCrudOperation<void>(
          Future.value(const EffectiveFrontCrudPermission(canRead: true)),
          () async => called = true,
          canUpdate: true,
        ),
        throwsStateError,
      );
      expect(called, isFalse);

      await runMermaCrudOperation<void>(
        Future.value(
          const EffectiveFrontCrudPermission(canRead: true, canUpdate: true),
        ),
        () async => called = true,
        canUpdate: true,
      );
      expect(called, isTrue);
    },
  );

  testWidgets(
    'R+C permite crear por CRUD aunque rol no sea admin o encargado',
    (tester) async {
      await _pumpGestion(
        tester,
        const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
      );

      expect(find.byTooltip('Nuevo archivo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final permission in const {
    'sin lectura': EffectiveFrontCrudPermission(canCreate: true),
    'sin creación': EffectiveFrontCrudPermission(canRead: true),
  }.entries) {
    testWidgets('no muestra crear ${permission.key}', (tester) async {
      await _pumpGestion(tester, permission.value);

      expect(find.byTooltip('Nuevo archivo'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('R solo oculta CRUD y mantiene detalle de lectura', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      const EffectiveFrontCrudPermission(canRead: true),
    );

    expect(find.text('DOCMER: M-1'), findsOneWidget);
    expect(find.text('Agregar artículo'), findsNothing);
    expect(find.text('Solicitar autorización'), findsNothing);
    expect(find.text('Anular'), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.delete), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('U habilita transición y edición sin conceder C ni D', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      const EffectiveFrontCrudPermission(canRead: true, canUpdate: true),
    );

    expect(find.text('Agregar artículo'), findsNothing);
    expect(find.text('Solicitar autorización'), findsOneWidget);
    expect(find.text('Anular'), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpGestion(
  WidgetTester tester,
  EffectiveFrontCrudPermission permission,
) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(900, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((ref) => _Auth(ref, roleId: 2)),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          return permission;
        }),
        mermaContextoProvider.overrideWith(
          (ref) async => const MermaContexto(
            roleName: 'ANALISTA DE TALLER',
            isAdmin: false,
            isInventoryRole: false,
          ),
        ),
        mermaSucursalesProvider.overrideWith((ref, vista) async => ['DF14']),
        mermaGestionCabecerasProvider.overrideWith(
          (ref, suc) async =>
              throw StateError('Aislar el AppBar en esta prueba'),
        ),
      ],
      child: const MaterialApp(home: MermaGestionPage()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDetail(
  WidgetTester tester,
  EffectiveFrontCrudPermission permission,
) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(_EmptyStorage()),
        authControllerProvider.overrideWith((ref) => _Auth(ref)),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          if (query == mermaGestionCrudQuery) return permission;
          return const EffectiveFrontCrudPermission();
        }),
        mermaContextoProvider.overrideWith(
          (ref) async => const MermaContexto(
            roleName: 'ADMIN',
            isAdmin: true,
            isInventoryRole: false,
          ),
        ),
        mermaDetalleProvider.overrideWith((ref, docmer) async => _document()),
        mermaMotivosProvider.overrideWith((ref) async => const []),
        mermaAreasProvider.overrideWith((ref) async => const []),
      ],
      child: const MaterialApp(home: MermaDetailPage(docmer: 'M-1')),
    ),
  );
  await tester.pumpAndSettle();
}

MermaDocModel _document() => MermaDocModel(
  docmer: 'M-1',
  suc: 'DF14',
  user: 'TEST',
  estatus: 'ABIERTO',
  idEstatus: 1,
  narts: 1,
  total: 10,
  detalle: [
    MermaDetalleModel(idpd: 'D-1', art: 'ART-1', ctd: 1, cto: 10, ctot: 10),
  ],
);

Dio _dio(_RecordingAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://merma.test'))
      ..httpClientAdapter = adapter;

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Object payload = switch (options.path) {
      '/mermas/gestion/contexto' => const {
        'roleName': 'Rol diferente',
        'isAdmin': false,
        'isInventoryRole': true,
      },
      '/mermas/catalogos/sucursales' => const ['DF14'],
      '/mermas/consulta' => const {
        'items': [],
        'total': 0,
        'page': 1,
        'limit': 50,
      },
      _ => const [],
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

class _EmptyStorage extends Storage {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<DateTime?> getLastActivityAt() async => null;

  @override
  Future<String?> getRefreshToken() async => null;
}

class _PendingStorage extends _EmptyStorage {
  @override
  Future<DateTime?> getLastActivityAt() => Completer<DateTime?>().future;
}

class _Auth extends AuthController {
  _Auth(super.ref, {int roleId = 1}) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      userId: 1,
      username: 'TEST',
      suc: 'DF14',
      roleId: roleId,
      mustChangePassword: false,
    );
  }
}
