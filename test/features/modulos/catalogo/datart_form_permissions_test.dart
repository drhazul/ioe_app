import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_form_page.dart';

void main() {
  for (final canCreate in [false, true]) {
    testWidgets('alta individual exige R y C: C=$canCreate', (tester) async {
      await tester.pumpWidget(ProviderScope(overrides: [
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          expect(query.frontCode, 'DAT_JAA_CAT');
          expect(query.backendCode, 'datart');
          return EffectiveFrontCrudPermission(canRead: true, canCreate: canCreate);
        }),
      ], child: const MaterialApp(home: DatArtFormPage())));
      await tester.pumpAndSettle();
      final button = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Guardar'));
      expect(button.onPressed != null, canCreate);
    });
  }
  testWidgets('C sin R no habilita alta', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [
      effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async => const EffectiveFrontCrudPermission(canCreate: true)),
    ], child: const MaterialApp(home: DatArtFormPage())));
    await tester.pumpAndSettle();
    expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Guardar')).onPressed, isNull);
  });
}
