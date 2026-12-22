import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/devoluciones_proveedor/presentation/pages/devoluciones_proveedor_page.dart';
import 'package:ioe_app/features/modulos/devoluciones_proveedor/providers/devolucion_proveedor_providers.dart';

void main() {
  test('documentos no consultan API cuando falta permiso R', () async {
    final container = ProviderContainer(
      overrides: [
        effectiveFrontCrudPermissionProvider(devProvdCrudQuery).overrideWith(
          (ref) async => const EffectiveFrontCrudPermission(canCreate: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(devDocumentsProvider(const DevFilters()).future),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('sin R bloquea la pantalla y sus consultas de catálogo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(devProvdCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canUpdate: true),
          ),
        ],
        child: const MaterialApp(home: DevolucionesProveedorPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para devoluciones.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Nueva devolución'), findsNothing);
    expect(find.byTooltip('Enviar a tránsito'), findsNothing);
  });

  testWidgets('R-only retains consultation and hides C/U actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(devProvdCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          devProvidersProvider.overrideWith((ref) async => const []),
          devBranchesProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: DevolucionesProveedorPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Devoluciones a proveedor'), findsOneWidget);
    expect(find.text('Documento'), findsOneWidget);
    expect(find.byTooltip('Nueva devolución'), findsNothing);
    expect(find.byTooltip('Enviar a tránsito'), findsNothing);
  });

  testWidgets('R/C/U/D conservan alta y tránsito', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(devProvdCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canRead: true,
              canCreate: true,
              canUpdate: true,
              canDelete: true,
            ),
          ),
          devProvidersProvider.overrideWith((ref) async => const []),
          devBranchesProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: DevolucionesProveedorPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Nueva devolución'), findsOneWidget);
    expect(find.byTooltip('Enviar a tránsito'), findsOneWidget);
    expect(find.text('Documento'), findsOneWidget);
  });
}
