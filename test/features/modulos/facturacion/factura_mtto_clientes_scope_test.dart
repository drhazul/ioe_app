import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/factura_mtto_cliente_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/datcatreg_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/datcatreg_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/datcatuso_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/datcatuso_providers.dart';

const _client = <String, dynamic>{
  'IDC': 81,
  'RAZONSOCIALRECEPTOR': 'Cliente Demo',
  'RFCRECEPTOR': 'XAXX010101000',
  'EMAILRECEPTOR': 'cliente@example.test',
  'RFCEMISOR': 'AAA010101AAA',
  'USOCFDI': 'G03',
  'CODIGOPOSTALRECEPTOR': '01000',
  'REGIMENFISCALRECEPTOR': 601,
  'SUC': 'DF01',
};
const _branches = ['DF01', 'DF02'];

void main() {
  test(
    'mtto and credit calls carry separate view; POS calls remain unscoped',
    () async {
      final requests = <RequestOptions>[];
      final api = ClientesApi(_dio(requests));

      await api.fetchClientes(suc: 'DF01', vista: 'mtto');
      expect(requests.last.queryParameters['vista'], 'mtto');
      await api.fetchCliente('81', vista: 'mtto');
      expect(requests.last.queryParameters['vista'], 'mtto');
      await api.fetchAuthorizedSucursales(vista: 'mtto');
      expect(requests.last.queryParameters, {'vista': 'mtto'});
      await api.updateCliente('81', const {}, vista: 'mtto');
      expect(requests.last.queryParameters, {'vista': 'mtto'});

      await api.fetchClientes(vista: 'credito');
      expect(requests.last.queryParameters['vista'], 'credito');
      await api.fetchCliente('81', vista: 'credito');
      expect(requests.last.queryParameters['vista'], 'credito');
      await api.fetchAuthorizedSucursales(vista: 'credito');
      expect(requests.last.queryParameters, {'vista': 'credito'});
      await api.updateCliente('81', const {}, vista: 'credito');
      expect(requests.last.queryParameters, {'vista': 'credito'});

      await api.fetchClientes(suc: 'DF01');
      expect(requests.last.queryParameters, contains('suc'));
      expect(requests.last.queryParameters, isNot(contains('vista')));
      await api.fetchCliente('81');
      expect(requests.last.queryParameters, isNot(contains('vista')));
      await api.fetchAuthorizedSucursales();
      expect(requests.last.queryParameters, isEmpty);
      await api.updateCliente('81', const {});
      expect(requests.last.queryParameters, isEmpty);
      await api.createCliente(const {'RAZONSOCIALRECEPTOR': 'Cliente POS'});
      expect(requests.last.method, 'POST');
      expect(requests.last.queryParameters, isEmpty);
    },
  );

  testWidgets('read denial blocks data even when total access is reported', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final permissionQueries = <EffectiveFrontCrudQuery>[];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(_dio(requests)),
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            permissionQueries.add(query);
            return const EffectiveFrontCrudPermission(
              canRead: false,
              canUpdate: true,
              accesoTotal: true,
            );
          }),
        ],
        child: const MaterialApp(home: FacturaMttoClientePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(permissionQueries, const [
      EffectiveFrontCrudQuery(
        frontCode: 'FACTURA_MTTOCLIENTE',
        backendCode: 'factclientshp',
      ),
    ]);
    expect(requests, isEmpty);
    expect(
      find.text('No tienes permiso de lectura para clientes.'),
      findsOneWidget,
    );
  });

  testWidgets('credit screen requests credit scope, not maintenance scope', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final permissionQueries = <EffectiveFrontCrudQuery>[];
    String? sucursalesFront;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(_dio(requests, branches: ['DF01'])),
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            permissionQueries.add(query);
            return const EffectiveFrontCrudPermission(canRead: true);
          }),
          sucursalesForFrontProvider.overrideWith((ref, front) async {
            sucursalesFront = front;
            return const [
              SucursalModel(
                suc: 'DF01',
                desc: 'Sucursal Crédito',
                rfc: 'AAA010101AAA',
              ),
            ];
          }),
          datCatRegListProvider.overrideWith((ref, front) async => []),
          datCatUsoListProvider.overrideWith((ref, front) async => []),
        ],
        child: const MaterialApp(
          home: FacturaMttoClientePage(mostrarCredito: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(permissionQueries.single.frontCode, 'GES_CRED');
    expect(permissionQueries.single.backendCode, 'factclientshp');
    expect(sucursalesFront, 'GES_CRED');
    expect(requests.first.path, '/factclientshp/sucursales-autorizadas');
    expect(requests.map((request) => request.path), contains('/factclientshp'));
    expect(
      requests.every(
        (request) => request.queryParameters['vista'] == 'credito',
      ),
      isTrue,
    );
    expect(find.text('DF01 - Sucursal Crédito'), findsOneWidget);
  });

  testWidgets('R without U shows scoped rows read-only and sends no update', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <RequestOptions>[];
    final permissionQueries = <EffectiveFrontCrudQuery>[];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(_dio(requests)),
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            permissionQueries.add(query);
            return const EffectiveFrontCrudPermission(
              canRead: true,
              canUpdate: false,
              canCreate: false,
              accesoTotal: true,
            );
          }),
          sucursalesForFrontProvider.overrideWith(
            (ref, front) async => const [
              SucursalModel(
                suc: 'DF01',
                desc: 'Sucursal 1',
                rfc: 'AAA010101AAA',
              ),
              SucursalModel(
                suc: 'DF02',
                desc: 'Sucursal 2',
                rfc: 'BBB010101BBB',
              ),
              SucursalModel(
                suc: 'DF99',
                desc: 'No autorizada',
                rfc: 'CCC010101CCC',
              ),
            ],
          ),
          datCatRegListProvider.overrideWith(
            (ref, front) async => <DatCatRegModel>[],
          ),
          datCatUsoListProvider.overrideWith(
            (ref, front) async => <DatCatUsoModel>[],
          ),
        ],
        child: const MaterialApp(home: FacturaMttoClientePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(permissionQueries.single.frontCode, 'FACTURA_MTTOCLIENTE');
    expect(requests.map((request) => request.path), [
      '/factclientshp/sucursales-autorizadas',
      '/factclientshp',
    ]);
    expect(requests[0].queryParameters, {'vista': 'mtto'});
    expect(requests[1].queryParameters['vista'], 'mtto');
    expect(requests[1].queryParameters, isNot(contains('suc')));
    expect(find.text('Cliente externo'), findsNothing);

    final branchDropdown = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButton<String?> &&
          widget.items?.any(
                (item) =>
                    item.value == null &&
                    item.child is Text &&
                    (item.child as Text).data == 'Todas las sucursales',
              ) ==
              true,
    );
    final branchOptions = tester
        .widget<DropdownButton<String?>>(branchDropdown)
        .items!
        .map((item) => item.value)
        .toList();
    expect(branchOptions, [null, 'DF01', 'DF02']);
    await tester.tap(branchDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DF02 - Sucursal 2'));
    await tester.pumpAndSettle();

    expect(requests.last.path, '/factclientshp');
    expect(requests.last.queryParameters['suc'], 'DF02');
    expect(requests.last.queryParameters['vista'], 'mtto');
    expect(find.text('Cliente Demo'), findsNothing);
    expect(find.text('Cliente DF02'), findsOneWidget);
    expect(find.text('Cliente externo'), findsNothing);

    await tester.tap(find.text('Cliente DF02').first);
    await tester.pumpAndSettle();

    expect(
      find.text('Solo lectura: no tienes permiso de actualización.'),
      findsOneWidget,
    );
    final saveButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Guardar cambios'),
    );
    expect(saveButton.onPressed, isNull);
    expect(find.text('Nuevo'), findsNothing);
    expect(requests.any((request) => request.method == 'PATCH'), isFalse);
    expect(requests.any((request) => request.method == 'POST'), isFalse);
  });
}

Dio _dio(List<RequestOptions> requests, {List<String> branches = _branches}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options);
        final dynamic data;
        if (options.path == '/factclientshp/sucursales-autorizadas') {
          data = branches;
        } else if (options.path == '/factclientshp' &&
            options.method == 'GET') {
          data = [
            _client,
            _clientAt(id: 82, name: 'Cliente DF02', suc: 'DF02'),
            _clientAt(id: 99, name: 'Cliente externo', suc: 'DF99'),
          ];
        } else {
          data = _client;
        }
        handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: data),
        );
      },
    ),
  );
  return dio;
}

Map<String, dynamic> _clientAt({
  required int id,
  required String name,
  required String suc,
}) => {..._client, 'IDC': id, 'RAZONSOCIALRECEPTOR': name, 'SUC': suc};
