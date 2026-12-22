import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_policy.dart';
import 'package:ioe_app/features/masterdata/datmodulos/datmodulos_models.dart';
import 'package:ioe_app/features/masterdata/datmodulos/datmodulos_page.dart';
import 'package:ioe_app/features/masterdata/datmodulos/datmodulos_providers.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';

void main() {
  const module = DatModuloModel(
    id: 1,
    codigo: 'DAT_TEST',
    nombre: 'Módulo de prueba',
    depto: 'PRUEBAS',
    activo: true,
    fcrn: null,
  );

  for (final admin in [false, true]) {
    testWidgets(
      'lista DATMODULOS directa ${admin ? 'habilita' : 'bloquea'} escritura según ADMIN',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              masterDataTotalProvider.overrideWith((_) async => true),
              usersAdminCapabilityProvider.overrideWith((_) async => admin),
              datmodulosListProvider.overrideWith((_) async => [module]),
            ],
            child: const MaterialApp(home: AccessConfigPage(DatmodulosPage())),
          ),
        );
        await tester.pumpAndSettle();

        final deleteButton = tester.widget<IconButton>(
          find.byWidgetPredicate(
            (widget) => widget is IconButton && widget.tooltip == 'Eliminar',
          ),
        );
        final editButton = tester.widget<IconButton>(
          find.byWidgetPredicate(
            (widget) => widget is IconButton && widget.tooltip == 'Editar',
          ),
        );

        expect(find.text('Módulo de prueba'), findsOneWidget);
        expect(
          find.byType(FloatingActionButton),
          admin ? findsOneWidget : findsNothing,
        );
        expect(editButton.onPressed != null, admin);
        expect(deleteButton.onPressed != null, admin);
      },
    );
  }
}
