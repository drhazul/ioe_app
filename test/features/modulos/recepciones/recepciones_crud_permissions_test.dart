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
import 'package:ioe_app/features/modulos/recepciones/data/recepciones_api.dart';
import 'package:ioe_app/features/modulos/recepciones/presentation/pages/recepcion_detail_page.dart';
import 'package:ioe_app/features/modulos/recepciones/presentation/pages/recepciones_page.dart';
import 'package:ioe_app/features/modulos/recepciones/providers/recepciones_provider.dart';

void main() {
  test('Recepciones resuelve el par Front/Backend configurado', () async {
    EffectiveFrontCrudQuery? actualQuery;
    final container = ProviderContainer(
      overrides: [
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          actualQuery = query;
          return const EffectiveFrontCrudPermission(canRead: true);
        }),
      ],
    );
    addTearDown(container.dispose);

    final permission = await container.read(
      recepcionesCrudPermissionProvider.future,
    );

    expect(
      actualQuery,
      const EffectiveFrontCrudQuery(
        frontCode: 'DAT_REC',
        backendCode: 'recepciones',
      ),
    );
    expect(permission.canRead, isTrue);
    expect(permission.canCreate, isFalse);
    expect(permission.canUpdate, isFalse);
    expect(permission.canDelete, isFalse);
  });

  testWidgets('sin R no consulta API desde lista ni detalle directo', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final requests = <String>[];
    final dio = _recordingDio(requests);
    final container = _container(
      dio: dio,
      permission: const EffectiveFrontCrudPermission(),
      roleId: 13008,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RecepcionesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('No tienes permiso de consulta para Recepciones.'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de consulta para Recepciones.'),
      findsOneWidget,
    );
    expect(requests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('R sin C no habilita alta en estado permitido', (tester) async {
    _setLargeTestViewport(tester);
    final requests = <String>[];
    final container = _container(
      dio: _recordingDio(requests),
      permission: const EffectiveFrontCrudPermission(canRead: true),
      roleId: 13008,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Completar recepción física'), findsOneWidget);
    final completion = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Completar recepción física'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(completion.onPressed, isNull);
    expect(requests.where((path) => path == 'POST /recepciones/OC-1'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('R+C permite alta de encargado en O.C. PROCESADO', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final requests = <String>[];
    final container = _container(
      dio: _recordingDio(requests),
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
      ),
      roleId: 13008,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(Checkbox).last);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completar recepción física'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar recepción física'));
    await tester.pumpAndSettle();

    expect(requests, contains('POST /recepciones/OC-1'));
    expect(
      requests.where(
        (path) => path.startsWith('POST ') && path.contains('/borrador'),
      ),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('flujo de revisión que crea y actualiza exige C+U', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final requests = <String>[];
    final container = _container(
      dio: _recordingDio(requests),
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
      ),
      roleId: 2,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();

    final validate = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Validar recepción'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(validate.onPressed, isNull);
    expect(requests.where((path) => path.startsWith('POST ')), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('U habilita edición solo para rol/estado permitido', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final withoutUpdateRequests = <String>[];
    final withoutUpdate = _container(
      dio: _recordingDio(
        withoutUpdateRequests,
        orderStatus: 'PROCESADO',
        documentStatus: 'VALIDADO',
        canAuthorize: true,
      ),
      permission: const EffectiveFrontCrudPermission(canRead: true),
      roleId: 2,
    );
    addTearDown(withoutUpdate.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: withoutUpdate,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar datos'), findsNothing);
    expect(find.byTooltip('Editar costo'), findsNothing);
    expect(find.text('Rechazar'), findsNothing);
    expect(find.text('Contabilizar'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    withoutUpdate.dispose();

    final withUpdateRequests = <String>[];
    final withUpdate = _container(
      dio: _recordingDio(
        withUpdateRequests,
        orderStatus: 'PROCESADO',
        documentStatus: 'VALIDADO',
        canAuthorize: false,
      ),
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canUpdate: true,
      ),
      roleId: 2,
    );
    addTearDown(withUpdate.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: withUpdate,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar datos'), findsOneWidget);
    expect(find.byTooltip('Editar costo'), findsOneWidget);
    expect(find.text('Rechazar'), findsNothing);
    expect(find.text('Contabilizar'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    withUpdate.dispose();

    final wrongRoleRequests = <String>[];
    final wrongRole = _container(
      dio: _recordingDio(
        wrongRoleRequests,
        orderStatus: 'PROCESADO',
        documentStatus: 'VALIDADO',
        canAuthorize: true,
      ),
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canUpdate: true,
      ),
      roleId: 9005,
    );
    addTearDown(wrongRole.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: wrongRole,
        child: const MaterialApp(home: RecepcionDetailPage(nped: 'OC-1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar datos'), findsNothing);
    expect(find.byTooltip('Editar costo'), findsNothing);
    expect(find.text('Rechazar'), findsOneWidget);
    expect(find.text('Contabilizar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _setLargeTestViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProviderContainer _container({
  required Dio dio,
  required EffectiveFrontCrudPermission permission,
  required int roleId,
}) => ProviderContainer(
  overrides: [
    storageProvider.overrideWithValue(_EmptyStorage()),
    authControllerProvider.overrideWith((ref) => _Auth(ref, roleId)),
    dioProvider.overrideWithValue(dio),
    recepcionesApiProvider.overrideWith((ref) => RecepcionesApi(dio)),
    effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
      expect(query, recepcionesCrudQuery);
      return permission;
    }),
  ],
);

Dio _recordingDio(
  List<String> requests, {
  String orderStatus = 'PROCESADO',
  String documentStatus = 'RECEPCION_FISICA',
  bool canAuthorize = false,
}) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add('${options.method} ${options.path}');
        final data = switch ('${options.method} ${options.path}') {
          'GET /recepciones/OC-1' => _orderJson(
            orderStatus: orderStatus,
            documentStatus: documentStatus,
          ),
          'GET /recepciones/OC-1/borrador' => {'existe': false},
          'GET /recepciones/documentos/REC-1' => _documentJson(
            status: documentStatus,
            canAuthorize: canAuthorize,
          ),
          'POST /recepciones/OC-1' => _documentJson(
            status: 'RECEPCION_FISICA',
            canAuthorize: false,
          ),
          _ => <dynamic>[],
        };
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            data: data,
            statusCode: 200,
          ),
        );
      },
    ),
  );
  return dio;
}

Map<String, dynamic> _orderJson({
  required String orderStatus,
  required String documentStatus,
}) => {
  'nped': 'OC-1',
  'suc': 'DF01',
  'nprov': 1,
  'proveedor': 'Proveedor prueba',
  'estatus': orderStatus,
  'nart': 1,
  'solicitado': 10,
  'recibido': 0,
  'pendiente': 10,
  'docrecActivo': documentStatus == 'RECEPCION_FISICA' ? null : 'REC-1',
  'estatusRecepcion': documentStatus == 'RECEPCION_FISICA'
      ? null
      : documentStatus,
  'detalle': [
    {
      'idped': 'LINEA-1',
      'pos': 1,
      'art': 'ART-1',
      'des': 'Artículo de prueba',
      'uncom': 'PZA',
      'solicitado': 10,
      'recibido': 0,
      'pendiente': 10,
      'costo': 5,
    },
  ],
  'recepciones': <dynamic>[],
  'permisos': {'autorizar': true, 'verInformacionFinanciera': true},
};

Map<String, dynamic> _documentJson({
  required String status,
  required bool canAuthorize,
}) => {
  'docrec': 'REC-1',
  'nped': 'OC-1',
  'estatus': status,
  'tipoRecepcion': 'TOTAL',
  'tipoDocumento': 'PENDIENTE',
  'suc': 'DF01',
  'proveedor': 'Proveedor prueba',
  'detalle': [
    {
      'idrec': 'REC-LINEA-1',
      'idped': 'LINEA-1',
      'pos': 1,
      'art': 'ART-1',
      'des': 'Artículo de prueba',
      'unidad': 'PZA',
      'cantidadSolicitada': 10,
      'cantidadRecibida': 10,
      'cantidadAceptada': 10,
      'costo': 5,
      'calidadEstado': 'APROBADO',
    },
  ],
  'guias': <dynamic>[],
  'incidencias': <dynamic>[],
  'permisos': {'autorizar': canAuthorize},
};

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

class _Auth extends AuthController {
  _Auth(super.ref, int roleId) {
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
}
