import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/promociones/promociones_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/promociones/promociones_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/promociones/promociones_providers.dart';

void main() {
  testWidgets('sin permiso de lectura no consulta datos de promociones', (
    tester,
  ) async {
    var promoReads = 0;
    final container = ProviderContainer(
      overrides: [
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          expect(
            query,
            const EffectiveFrontCrudQuery(
              frontCode: 'PV_PROMO_GES',
              backendCode: 'promociones',
            ),
          );
          return const EffectiveFrontCrudPermission();
        }),
        promocionesListProvider.overrideWith((ref) async {
          promoReads++;
          return const [];
        }),
        promoSucursalesProvider.overrideWith((ref) async => const []),
        promoTiposPromocionProvider.overrideWith((ref) async => const []),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PromocionesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para promociones.'),
      findsOneWidget,
    );
    expect(promoReads, 0);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('solo lectura muestra consulta y oculta acciones de escritura', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(_PendingStorage()),
        authControllerProvider.overrideWith((ref) => _Auth(ref)),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          return const EffectiveFrontCrudPermission(canRead: true);
        }),
        promocionesListProvider.overrideWith(
          (ref) async => const [
            PromocionModel(
              idProm: 7,
              suc: 'DF01',
              tProm: 'NORMAL',
              tipoDesc: 'GENERAL',
              descPromo: 'Promoción prueba',
              est: 1,
              prioridad: 1,
            ),
          ],
        ),
        promoSucursalesProvider.overrideWith((ref) async => const []),
        promoTiposPromocionProvider.overrideWith((ref) async => const []),
        promoConfigProvider.overrideWith((ref, idProm) async => null),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PromocionesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Promoción prueba'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Editar'), findsNothing);
    expect(find.text('Configuración'), findsNothing);
    expect(find.text('Inactivar'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _PendingStorage extends Storage {
  @override
  Future<DateTime?> getLastActivityAt() => Completer<DateTime?>().future;
}

class _Auth extends AuthController {
  _Auth(super.ref) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      userId: 1,
      username: 'TEST',
      suc: 'DF01',
      roleId: 2,
      mustChangePassword: false,
    );
  }
}
