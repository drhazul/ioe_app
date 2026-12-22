import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_policy.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';

void main() {
  for (final total in [false, true]) {
    testWidgets('Ruta directa con acceso total $total', (tester) async {
      var builds = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            masterDataTotalProvider.overrideWith((_) async => total),
            usersAdminCapabilityProvider.overrideWith((_) async => false),
          ],
          child: MaterialApp(
            home: TotalAccessPage(
              Builder(
                builder: (_) {
                  builds++;
                  return const Text('Administración');
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(builds, total ? greaterThan(0) : equals(0));
      expect(
        find.text('Se requiere acceso total.'),
        total ? findsNothing : findsOneWidget,
      );
    });
    testWidgets('Datos Maestros con acceso total $total', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            masterDataTotalProvider.overrideWith((_) async => total),
            usersAdminCapabilityProvider.overrideWith((_) async => false),
          ],
          child: const MaterialApp(home: MasterDataPage()),
        ),
      );
      await tester.pumpAndSettle();
      for (final name in [
        'Catálogo de Cuentas',
        'Visibilidad de estados de órdenes de trabajo',
        'Formas de pago (DAT_FORM)',
      ]) {
        expect(find.text(name), total ? findsOneWidget : findsNothing);
      }
      expect(find.text('Roles'), total ? findsOneWidget : findsNothing);
      expect(
        find.text('Puestos (usa Roles)'),
        total ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Datos Maestros (Empresa y Reglas)'),
        total ? findsOneWidget : findsNothing,
      );
      expect(find.text('Departamentos'), findsOneWidget);
    });
  }

  testWidgets('menú admin sigue capacidad del servidor, no IDROL local', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          masterDataTotalProvider.overrideWith((_) async => false),
          usersAdminCapabilityProvider.overrideWith((_) async => true),
        ],
        child: const MaterialApp(home: MasterDataPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Parámetros de sesión'), findsOneWidget);
  });

  testWidgets('configuración Front exige total para leer y ADMIN para editar', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('front-config-denied-read'),
        overrides: [
          masterDataTotalProvider.overrideWith((_) async => false),
          usersAdminCapabilityProvider.overrideWith((_) async => false),
        ],
        child: const MaterialApp(home: AccessConfigPage(Text('Módulos Front'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Se requiere acceso total.'), findsOneWidget);
    expect(find.text('Módulos Front'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('front-config-denied-write'),
        overrides: [
          masterDataTotalProvider.overrideWith((_) async => true),
          usersAdminCapabilityProvider.overrideWith((_) async => false),
        ],
        child: const MaterialApp(
          home: AccessConfigPage(Text('Editar módulo'), write: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Solo ADMIN puede modificar accesos.'), findsOneWidget);
    expect(find.text('Editar módulo'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('front-config-allowed-write'),
        overrides: [
          masterDataTotalProvider.overrideWith((_) async => true),
          usersAdminCapabilityProvider.overrideWith((_) async => true),
        ],
        child: const MaterialApp(
          home: AccessConfigPage(Text('Editar módulo'), write: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar módulo'), findsOneWidget);
  });

  testWidgets('sin capacidad admin se ocultan entradas administrativas', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          masterDataTotalProvider.overrideWith((_) async => true),
          usersAdminCapabilityProvider.overrideWith((_) async => false),
        ],
        child: const MaterialApp(home: MasterDataPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Parámetros de sesión'), findsNothing);
  });

  testWidgets('parámetros de sesión dependen de capacidad Admin del servidor', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((_) async => false),
        ],
        child: const MaterialApp(
          home: AdminCapabilityPage(Text('Parámetros protegidos')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Parámetros protegidos'), findsNothing);
    expect(find.text('Acceso exclusivo de ADMIN.'), findsOneWidget);
  });
}
