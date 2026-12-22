import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_api.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_detalle_page.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_models.dart';
import 'package:ioe_app/features/modulos/pagos_servicios/ps_providers.dart';

class RecordingApi extends PsApi {
  RecordingApi() : super(Dio());
  int calls = 0;
  @override
  Future<void> deleteLine({required String idFol, required String art}) async {
    calls++;
  }
}

void main() {
  for (final delete in [true, false]) {
    testWidgets('eliminar depende de D: $delete', (tester) async {
      tester.view.physicalSize = const Size(1800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = RecordingApi();
      var reads = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            psCrudProvider.overrideWith((ref) async {
              reads++;
              return EffectiveFrontCrudPermission(
                canRead: true,
                canUpdate: !delete,
                canDelete: delete && reads == 1,
              );
            }),
            psApiProvider.overrideWith((ref) => api),
            psDetalleProvider.overrideWith(
              (ref, id) async => PsDetalleResponse(
                header: PsDetalleHeader(idfol: 'F1', esta: 'PENDIENTE'),
                ticket: [PsTicketLine(art: 'A1')],
                servicios: [],
                referenciasGasto: [],
              ),
            ),
          ],
          child: const MaterialApp(home: PsDetallePage(idFol: 'F1')),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Eliminar'),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed != null, delete);
      if (delete) {
        await tester.tap(find.byTooltip('Eliminar'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
        await tester.pumpAndSettle();
        expect(reads, greaterThan(1));
        expect(api.calls, 0);
      }
    });
  }
}
