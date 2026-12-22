import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_action_page.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_providers.dart';

void main() {
  testWidgets('without R blocks Trabajo Terminado page', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoTerminadoCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canUpdate: true),
          ),
        ],
        child: const MaterialApp(
          home: OrdenesTrabajoActionPage(
            action: OrdenesTrabajoInitialAction.trabajoTerminado,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para trabajo terminado.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('R without U allows validation page but blocks submit', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoTerminadoCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(
          home: OrdenesTrabajoActionPage(
            action: OrdenesTrabajoInitialAction.trabajoTerminado,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ORDs: Trabajo terminado'), findsWidgets);
    final submit = tester.widget<ElevatedButton>(
      find.widgetWithIcon(ElevatedButton, Icons.task_alt),
    );
    expect(submit.onPressed, isNull);
  });

  testWidgets('R and U enable Trabajo Terminado submit', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoTerminadoCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canRead: true,
              canUpdate: true,
            ),
          ),
        ],
        child: const MaterialApp(
          home: OrdenesTrabajoActionPage(
            action: OrdenesTrabajoInitialAction.trabajoTerminado,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final submit = tester.widget<ElevatedButton>(
      find.widgetWithIcon(ElevatedButton, Icons.task_alt),
    );
    expect(submit.onPressed, isNotNull);
  });
}
