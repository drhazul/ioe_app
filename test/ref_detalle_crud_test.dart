import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/pago/ref_detalle/ref_detalle_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/pago/ref_detalle/ref_detalle_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/pago/ref_detalle/ref_detalle_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/pago/ref_detalle/ref_detalle_providers.dart';

class _References extends RefDetalleApi {
  _References() : super(Dio());
  int calls = 0;
  @override
  Future<List<RefDetalleItem>> fetchByFolio({
    required String idfol,
    String? tipo,
  }) async {
    calls++;
    return [
      RefDetalleItem.fromJson({
        'IDREF': 'R1',
        'SUC': 'DF01',
        'IDFOL': idfol,
        'TIPO': tipo,
        'IMPT': 1,
      }),
    ];
  }
}

void main() {
  for (final policy in ['', 'R', 'RC', 'RU', 'RD', 'RCUD', 'CUD']) {
    testWidgets('Referencias con permisos [$policy]', (tester) async {
      final api = _References();
      final flags = EffectiveFrontCrudPermission(
        canRead: policy.contains('R'),
        canCreate: policy.contains('C'),
        canUpdate: policy.contains('U'),
        canDelete: policy.contains('D'),
      );
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            refDetalleCrudProvider.overrideWith((ref) async => flags),
            refDetalleApiProvider.overrideWithValue(api),
          ],
          child: const MaterialApp(
            home: RefDetallePage(
              args: RefDetallePageArgs(
                idfol: 'F',
                suc: 'DF01',
                idc: 2,
                opv: 'opv',
                rfcEmisor: 'XAXX010101000',
                tipo: 'TARJETA',
                impt: 1,
                maxImpt: 1,
                rqfac: false,
                initialIdref: 'R1',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.calls, flags.canRead ? 1 : 0);
      if (!flags.canRead) {
        expect(
          find.text('Sin permiso de lectura de referencias'),
          findsOneWidget,
        );
        expect(find.text('Crear Ref.'), findsNothing);
        return;
      }
      for (final entry in {
        'Crear Ref.': flags.canCreate,
        'Eliminar seleccionada': flags.canDelete,
        'Seleccionar / Guardar': flags.canUpdate,
      }.entries) {
        final button = find.ancestor(
          of: find.text(entry.key),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(
          tester.widget<ButtonStyleButton>(button).onPressed != null,
          entry.value,
          reason: entry.key,
        );
      }
    });
  }
}
