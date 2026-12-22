import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/retiros/retiros_panel_page.dart';
import 'package:ioe_app/features/modulos/retiros/retiro_detalle_page.dart';
import 'package:ioe_app/features/modulos/retiros/retiros_models.dart';
import 'package:ioe_app/features/modulos/retiros/retiros_providers.dart';

void main() {
  testWidgets('revocar D durante confirmación impide eliminar aun con U', (tester) async {
    var canDelete = true;
    final container = ProviderContainer(overrides: [
      retirosCrudProvider.overrideWith((ref) async => EffectiveFrontCrudPermission(
        canRead: true, canUpdate: true, canDelete: canDelete,
      )),
      retirosFormasCatalogProvider.overrideWith((ref) async => []),
      retiroDetailProvider('R').overrideWith((ref) async => RetiroDetailResponse.fromJson({
        'header': {'IDRET': 'R', 'ESTA': 'ABIERTO'},
        'detalles': [{'IDFOR': 'D', 'FORMA': 'TARJETA', 'IMPF': 10}],
      })),
      retirosApiProvider.overrideWith((ref) => fail('No debe enviar DELETE')),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: RetiroDetallePage(idret: 'R')),
    ));
    await tester.pumpAndSettle();
    final remove = find.byIcon(Icons.delete_outline);
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pumpAndSettle();
    canDelete = false;
    container.invalidate(retirosCrudProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Se requiere permiso de lectura'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete_outline)).onPressed, isNull);
  });
  for (final flags in [
    const EffectiveFrontCrudPermission(),
    const EffectiveFrontCrudPermission(canRead: true),
    const EffectiveFrontCrudPermission(canRead: true, canCreate: true),
  ]) {
    testWidgets('Retiro parcial R=${flags.canRead} C=${flags.canCreate}', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            retirosCrudProvider.overrideWith((ref) async => flags),
            retirosTodayProvider.overrideWith((ref) async {
              calls++;
              return [];
            }),
          ],
          child: const MaterialApp(home: RetirosPanelPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, flags.canRead ? 1 : 0);
      final button = find.byType(FloatingActionButton);
      if (flags.canRead) {
        expect(
          tester.widget<FloatingActionButton>(button).onPressed != null,
          flags.canCreate,
        );
      } else {
        expect(button, findsNothing);
        expect(find.text('Sin permiso de lectura de retiros'), findsOneWidget);
      }
    });
  }
}
