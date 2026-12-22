import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/new_ord/new_ord_dialog.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/new_ord/new_ord_models.dart';

NewOrdDialogPayload payload() => NewOrdDialogPayload(
  idfol: 'DF01-TEST',
  art: 'ART-1',
  descArt: 'Artículo de prueba',
  ctd: 1,
  clien: 1,
  ncliente: 'Cliente de prueba',
  estado: 'PENDIENTE',
  suc: 'DF01',
  opv: 'TEST',
  ordExistente: 'ORD-1',
);

Future<void> openDialog(
  WidgetTester tester, {
  required bool canDeleteOrd,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => showNewOrdDialog(
            context,
            payload: payload(),
            canDeleteOrd: canDeleteOrd,
          ),
          child: const Text('Abrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('oculta eliminar ORD cuando Backend no concede D', (
    tester,
  ) async {
    await openDialog(tester, canDeleteOrd: false);

    expect(find.text('Eliminar'), findsNothing);
  });

  testWidgets('muestra eliminar ORD cuando Backend concede D', (tester) async {
    await openDialog(tester, canDeleteOrd: true);

    expect(find.text('Eliminar'), findsOneWidget);
  });
}
