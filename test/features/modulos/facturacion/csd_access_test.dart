import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_api.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_models.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_page.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_providers.dart';

void main() {
  test('CsdApi reads effective FACTURA_CSD capabilities', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test/api'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.method, 'GET');
          expect(options.path, '/cfdi/csd/capacidades');
          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              data: const {
                'canRead': true,
                'canCreate': false,
                'canUpdate': true,
                'canDelete': false,
              },
            ),
          );
        },
      ),
    );

    final result = await CsdApi(dio).capacidades();

    expect(result.canRead, isTrue);
    expect(result.canCreate, isFalse);
    expect(result.canUpdate, isTrue);
    expect(result.canDelete, isFalse);
  });

  test('QUADRUM requests only CSD state for supplied folios', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://ioe.test/api'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.method, 'POST');
          expect(options.path, '/cfdi/csd/folios/estado');
          expect(options.data, {
            'idFols': ['FOL-1'],
          });
          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              data: const [
                {
                  'idFol': 'FOL-1',
                  'tieneCsd': true,
                  'noCertificado': '1234567890',
                },
              ],
            ),
          );
        },
      ),
    );

    final result = await CsdApi(dio).estadosPorFolios(['FOL-1']);

    expect(result['FOL-1']?.tieneCsd, isTrue);
    expect(result['FOL-1']?.noCertificado, '1234567890');
  });

  testWidgets('CSD does not load shared list without effective read', (
    tester,
  ) async {
    _setLargeView(tester);
    var listRequests = 0;
    final container = ProviderContainer(
      overrides: [
        csdCapabilitiesProvider.overrideWith(
          (ref) async => const CsdCapabilities(
            canRead: false,
            canCreate: false,
            canUpdate: false,
            canDelete: false,
          ),
        ),
        csdListProvider.overrideWith((ref) async {
          listRequests++;
          return [_activeCsd];
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CsdPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Sin permiso de lectura para administrar certificados.'),
      findsOneWidget,
    );
    expect(find.text('Cargar o renovar certificado'), findsNothing);
    expect(listRequests, 0);
  });

  testWidgets('CSD create and update actions follow returned capabilities', (
    tester,
  ) async {
    _setLargeView(tester);
    final container = ProviderContainer(
      overrides: [
        csdCapabilitiesProvider.overrideWith(
          (ref) async => const CsdCapabilities(
            canRead: true,
            canCreate: true,
            canUpdate: true,
            canDelete: false,
          ),
        ),
        csdListProvider.overrideWith((ref) async => [_activeCsd]),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CsdPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cargar o renovar certificado'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Editar Quadrum'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('CSD read-only view hides create and disables updates', (
    tester,
  ) async {
    _setLargeView(tester);
    final container = ProviderContainer(
      overrides: [
        csdCapabilitiesProvider.overrideWith(
          (ref) async => const CsdCapabilities(
            canRead: true,
            canCreate: false,
            canUpdate: false,
            canDelete: false,
          ),
        ),
        csdListProvider.overrideWith((ref) async => [_activeCsd]),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CsdPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cargar o renovar certificado'), findsNothing);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Editar Quadrum'))
          .onPressed,
      isNull,
    );
  });
}

void _setLargeView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

const _activeCsd = CsdModel(
  rfc: 'AAA010101AAA',
  noCertificado: '1234567890',
  regimenFiscal: '612',
  codigoPostal: '12345',
  validoDesde: null,
  validoHasta: null,
  activo: true,
);
