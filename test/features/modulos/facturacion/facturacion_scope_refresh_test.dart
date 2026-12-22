import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_api.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_page.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_providers.dart'
    as manage;
import 'package:ioe_app/features/modulos/facturacion/facturacionview_page.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacionview_providers.dart'
    as view;

class TestAuth extends AuthController {
  TestAuth(super.ref);
  void setIdentity() {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      userId: 1,
      username: 'u',
      suc: 'DF01',
      roleId: 3,
      mustChangePassword: false,
    );
  }
}

final branches = StateProvider<List<FacturacionSucursal>>(
  (ref) => [
    const FacturacionSucursal(suc: 'DF01', desc: ''),
    const FacturacionSucursal(suc: 'DF02', desc: ''),
  ],
);
const empty = FacturacionPendientesPage(
  data: [],
  total: 0,
  page: 1,
  pageSize: 150,
  totalPages: 0,
);
void main() {
  for (final isView in [false, true]) {
    testWidgets(
      'sucursal revocada limpia selección ${isView ? 'VIEW' : 'FACTURA'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1600, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = ProviderContainer(
          overrides: [
            authControllerProvider.overrideWith((ref) => TestAuth(ref)),
            effectiveFrontCrudPermissionProvider.overrideWith(
              (ref, query) async => const EffectiveFrontCrudPermission(
                canRead: true,
                canUpdate: true,
              ),
            ),
            manage.facturacionSucursalesProvider.overrideWith(
              (ref) async => ref.watch(branches),
            ),
            view.facturacionSucursalesProvider.overrideWith(
              (ref) async => ref.watch(branches),
            ),
            view.facturacionGestionSucursalesProvider.overrideWith(
              (ref) async => ref.watch(branches),
            ),
            manage.facturasPendientesProvider.overrideWith(
              (ref) async => empty,
            ),
            view.facturasPendientesProvider.overrideWith((ref) async => empty),
          ],
        );
        addTearDown(c.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: MaterialApp(
              home: isView
                  ? const FacturacionViewPage()
                  : const FacturacionPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        (c.read(authControllerProvider.notifier) as TestAuth).setIdentity();
        await tester.pumpAndSettle();
        if (isView) {
          c.read(view.facturacionFilterSucProvider.notifier).state = 'DF01';
          c.read(view.selectedFacturaIdFolProvider.notifier).state = 'X';
        } else {
          c.read(manage.facturacionFilterSucProvider.notifier).state = 'DF01';
          c.read(manage.facturacionDraftFilterSucProvider.notifier).state =
              'DF02';
          c
              .read(manage.facturacionIdFolSelectionFilterProvider.notifier)
              .state = {
            'X',
          };
        }
        await tester.pump();
        c.read(branches.notifier).state = [
          const FacturacionSucursal(suc: 'DF02', desc: ''),
        ];
        await tester.pumpAndSettle();
        if (isView) {
          expect(c.read(view.facturacionFilterSucProvider), '');
          expect(c.read(view.selectedFacturaIdFolProvider), isNull);
        } else {
          expect(c.read(manage.facturacionFilterSucProvider), '');
          expect(c.read(manage.facturacionDraftFilterSucProvider), 'DF02');
          expect(
            c.read(manage.facturacionIdFolSelectionFilterProvider),
            isEmpty,
          );
        }
      },
    );
  }
}
