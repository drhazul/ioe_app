import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_api.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_models.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_pago_page.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_providers.dart';

void main() {
  testWidgets('paid persisted form needs D before delete is shown', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final api = _RecordingPsApi();

    await _pumpPaymentPage(
      tester,
      api: api,
      summary: _summary(esta: 'PAGADO', formas: [_persistedForma]),
      permission: const EffectiveFrontCrudPermission(canRead: true),
    );

    expect(find.byTooltip('Eliminar'), findsNothing);
    expect(api.deleteRequests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('paid persisted form delete uses D and keeps confirmation', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final api = _RecordingPsApi();

    await _pumpPaymentPage(
      tester,
      api: api,
      summary: _summary(esta: 'PAGADO', formas: [_persistedForma]),
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canDelete: true,
      ),
    );

    expect(find.byTooltip('Eliminar'), findsOneWidget);
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();

    expect(find.text('Eliminar forma de pago'), findsOneWidget);
    expect(api.deleteRequests, isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();

    expect(api.deleteRequests, ['F1/42']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending form removal remains local and uses U, not D', (
    tester,
  ) async {
    _setLargeTestViewport(tester);
    final api = _RecordingPsApi();

    await _pumpPaymentPage(
      tester,
      api: api,
      summary: _summary(esta: 'PENDIENTE'),
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canUpdate: true,
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PsPagoPage)),
    );
    container
        .read(psPagoDraftFormasProvider('F1').notifier)
        .add(
          PsFormaPagoDraftItem(localId: 'draft-1', form: 'EFECTIVO', impp: 50),
        );
    await tester.pumpAndSettle();

    expect(find.text(r'EFECTIVO - $50.00'), findsOneWidget);
    expect(find.byTooltip('Eliminar'), findsOneWidget);
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();

    expect(container.read(psPagoDraftFormasProvider('F1')), isEmpty);
    expect(api.deleteRequests, isEmpty);
    expect(find.text('Sin formas agregadas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

final _persistedForma = PsFormaPagoItem(
  idf: '42',
  idfol: 'F1',
  form: 'EFECTIVO',
  impp: 100,
);

class _RecordingPsApi extends PsApi {
  _RecordingPsApi() : super(Dio());

  final deleteRequests = <String>[];

  @override
  Future<PsPagoSummary> deleteFormaPago({
    required String idFol,
    required String idF,
  }) async {
    deleteRequests.add('$idFol/$idF');
    return _summary(esta: 'PENDIENTE');
  }
}

PsPagoSummary _summary({
  required String esta,
  List<PsFormaPagoItem> formas = const [],
}) => PsPagoSummary(
  idfol: 'F1',
  suc: 'DF01',
  esta: esta,
  total: 100,
  pagado: esta == 'PAGADO' ? 100 : 0,
  restante: esta == 'PAGADO' ? 0 : 100,
  cambio: 0,
  ivaIntegrado: 0,
  formas: formas,
);

Future<void> _pumpPaymentPage(
  WidgetTester tester, {
  required _RecordingPsApi api,
  required PsPagoSummary summary,
  required EffectiveFrontCrudPermission permission,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        psCrudProvider.overrideWith((ref) async => permission),
        psApiProvider.overrideWith((ref) => api),
        psPagoSummaryProvider.overrideWith((ref, idFol) async => summary),
        psFormasCatalogProvider.overrideWith((ref) async => const []),
      ],
      child: const MaterialApp(home: PsPagoPage(idFol: 'F1')),
    ),
  );
  await tester.pumpAndSettle();
}

void _setLargeTestViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
