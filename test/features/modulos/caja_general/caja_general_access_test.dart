import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/modulos/caja_general/app/caja_general_api.dart';
import 'package:ioe_app/features/modulos/caja_general/app/caja_general_models.dart';
import 'package:ioe_app/features/modulos/caja_general/app/caja_general_providers.dart';
import 'package:ioe_app/features/modulos/caja_general/app/entrega_opv_page.dart';

void main() {
  test('Operadores requiere lectura antes de consultar Caja', () async {
    final requests = <RequestOptions>[];
    final container = ProviderContainer(
      overrides: [
        cajaGeneralPermisosProvider.overrideWith(
          (ref) async => const EffectiveFrontCrudPermission(canRead: false),
        ),
        cajaGeneralApiProvider.overrideWith(
          (ref) => CajaGeneralApi(_cajaGeneralDio(requests)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await expectLater(
      container.read(cajaGeneralOperadoresProvider.future),
      throwsStateError,
    );
    expect(requests, isEmpty);
  });

  test('Operadores consulta solo el directorio de Caja', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.path, '/caja-general/operadores');
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'items': [
                  {'username': ' OPV01 ', 'suc': 'DF01', 'rolCodigo': 'OPV'},
                ],
              },
            ),
          );
        },
      ),
    );
    final operatorRow = (await CajaGeneralApi(dio).fetchOperadores()).single;
    expect(operatorRow.username, 'OPV01');
    expect(operatorRow.suc, 'DF01');
    expect(operatorRow.rolCodigo, 'OPV');
  });

  test('Caja General sucursales uses server scope and excludes 000', () async {
    final requests = <RequestOptions>[];
    final dio = _cajaGeneralDio(requests);

    final branches = await CajaGeneralApi(dio).fetchSucursalesAutorizadas();

    expect(requests.single.path, '/caja-general/sucursales');
    expect(branches.map((branch) => branch.suc).toList(), ['DF01', 'DF02']);
    expect(branches.map((branch) => branch.desc).toList(), [
      'Sucursal uno',
      'Sucursal dos',
    ]);
  });

  test(
    'permission mapping keeps read, close and reactivate gates separate',
    () {
      const readOnly = EffectiveFrontCrudPermission(canRead: true);
      const createOnly = EffectiveFrontCrudPermission(canCreate: true);
      const updateOnly = EffectiveFrontCrudPermission(canUpdate: true);

      expect(
        cajaGeneralHasPermission(readOnly, CajaGeneralCrudAction.read),
        isTrue,
      );
      expect(
        cajaGeneralHasPermission(readOnly, CajaGeneralCrudAction.create),
        isFalse,
      );
      expect(
        cajaGeneralHasPermission(createOnly, CajaGeneralCrudAction.create),
        isTrue,
      );
      expect(
        cajaGeneralHasPermission(createOnly, CajaGeneralCrudAction.update),
        isFalse,
      );
      expect(
        cajaGeneralHasPermission(updateOnly, CajaGeneralCrudAction.update),
        isTrue,
      );
      expect(
        cajaGeneralHasPermission(updateOnly, CajaGeneralCrudAction.create),
        isFalse,
      );
    },
  );

  test(
    'OPV summary requires R, C and U before any Caja General request',
    () async {
      final requests = <RequestOptions>[];
      final container = ProviderContainer(
        overrides: [
          cajaGeneralPermisosProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          cajaGeneralApiProvider.overrideWith(
            (ref) => CajaGeneralApi(_cajaGeneralDio(requests)),
          ),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(
          cajaGeneralEntregaOpvProvider(
            CajaGeneralFiltros(
              suc: 'DF01',
              fecha: DateTime(2026, 12, 18),
              opv: 'OPV01',
              tipo: 'GLOBAL',
            ),
          ).future,
        ),
        throwsA(isA<StateError>()),
      );
      expect(requests, isEmpty);
    },
  );

  test(
    'global summary accepts R-only, but only for server-returned branch',
    () async {
      final requests = <RequestOptions>[];
      final container = ProviderContainer(
        overrides: [
          cajaGeneralPermisosProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          cajaGeneralApiProvider.overrideWith(
            (ref) => CajaGeneralApi(_cajaGeneralDio(requests)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final summary = await container.read(
        cajaGeneralResumenGlobalProvider(
          CajaGeneralFiltros(
            suc: 'DF01',
            fecha: DateTime(2026, 12, 18),
            opv: '',
            tipo: 'GLOBAL',
          ),
        ).future,
      );
      final otherBranchAllowed = await container.read(
        cajaGeneralSucursalAutorizadaProvider('DF99').future,
      );

      expect(summary.hasPendingOpv, isFalse);
      expect(otherBranchAllowed, isFalse);
      expect(
        requests.map((request) => request.path),
        containsAll([
          '/caja-general/sucursales',
          '/caja-general/global/resumen',
        ]),
      );
    },
  );

  testWidgets('Cerrar entrega callback uses C and sends close request', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    await tester.pumpWidget(_opvPage(estado: 'ABIERTO', requests: requests));
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Cerrar entrega'),
    );
    expect(button.onPressed, isNotNull);

    await tester.tap(find.text('Cerrar entrega'));
    await tester.pumpAndSettle();

    expect(
      requests.any(
        (request) =>
            request.method == 'POST' &&
            request.path == '/caja-general/opv/cerrar',
      ),
      isTrue,
    );
  });

  testWidgets(
    'Reactivar entrega callback uses U and sends reactivation request',
    (tester) async {
      final requests = <RequestOptions>[];
      await tester.pumpWidget(_opvPage(estado: 'CERRADO', requests: requests));
      await tester.pumpAndSettle();

      final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Reactivar entrega'),
      );
      expect(button.onPressed, isNotNull);

      await tester.tap(find.text('Reactivar entrega'));
      await tester.pumpAndSettle();

      expect(
        requests.any(
          (request) =>
              request.method == 'POST' &&
              request.path == '/caja-general/opv/reactivar',
        ),
        isTrue,
      );
    },
  );

  testWidgets('JEFE DE CONTABILIDAD cannot bypass OPV restriction by URL', (
    tester,
  ) async {
    var summaryRequests = 0;
    await tester.pumpWidget(
      _opvPage(
        estado: 'ABIERTO',
        requests: [],
        jefeContabilidad: true,
        onSummaryRequested: () => summaryRequests++,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Entrega OPV bloqueada para rol JEFE DE CONTABILIDAD.'),
      findsOneWidget,
    );
    expect(summaryRequests, 0);
  });
}

Widget _opvPage({
  required String estado,
  required List<RequestOptions> requests,
  bool jefeContabilidad = false,
  VoidCallback? onSummaryRequested,
}) {
  final now = DateTime.now();
  return ProviderScope(
    overrides: [
      cajaGeneralPermisosProvider.overrideWith(
        (ref) async => const EffectiveFrontCrudPermission(
          canRead: true,
          canCreate: true,
          canUpdate: true,
        ),
      ),
      cajaGeneralSucursalesProvider.overrideWith(
        (ref) async => const [SucursalModel(suc: 'DF01')],
      ),
      cajaGeneralJefeContabilidadProvider.overrideWith(
        (ref) async => jefeContabilidad,
      ),
      cajaGeneralEntregaOpvProvider.overrideWith((ref, filtros) async {
        onSummaryRequested?.call();
        return _resumen(estado);
      }),
      cajaGeneralApiProvider.overrideWith(
        (ref) => CajaGeneralApi(_cajaGeneralDio(requests)),
      ),
    ],
    child: MaterialApp(
      home: EntregaOpvPage(
        suc: 'DF01',
        opv: 'OPV01',
        fecha: now,
        tipo: 'GLOBAL',
      ),
    ),
  );
}

CajaGeneralOpvResumen _resumen(String estado) => CajaGeneralOpvResumen(
  validation: null,
  header: CajaGeneralHeader(
    ide: 'IDE1',
    opv: 'OPV01',
    opvNombre: null,
    fcn: null,
    art: 0,
    trn: 0,
    dif: 0,
    esta: estado,
    suc: 'DF01',
  ),
  formasPago: const [],
  transacciones: const [],
  ventas: const [],
  efectivo: const [],
);

Dio _cajaGeneralDio(List<RequestOptions> requests) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add(options);
        final data = switch (options.path) {
          '/caja-general/sucursales' => {
            'ok': true,
            'items': [
              {'SUC': 'DF02', 'DESC': 'Sucursal dos'},
              {'SUC': '000', 'DESC': 'Global'},
              {'SUC': 'DF01', 'DESC': 'Sucursal uno'},
              {'SUC': 'DF01', 'DESC': 'Duplicada'},
            ],
          },
          '/caja-general/global/resumen' => {
            'forms': <Map<String, dynamic>>[],
            'transacciones': <Map<String, dynamic>>[],
            'ventas': <Map<String, dynamic>>[],
            'efectivo': <Map<String, dynamic>>[],
            'pendientes': <Map<String, dynamic>>[],
            'hasPendingOpv': false,
          },
          _ => <String, dynamic>{},
        };
        handler.resolve(Response(requestOptions: options, data: data));
      },
    ),
  );
  return dio;
}
