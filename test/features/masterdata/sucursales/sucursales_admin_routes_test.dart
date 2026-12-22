import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/core/sucursales_admin_routes.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursal_form_page.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_api.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_page.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';

class _SucursalesApi extends SucursalesApi {
  _SucursalesApi() : super(Dio(), Storage());

  @override
  Future<SucursalModel> fetchSucursal(String suc) async =>
      SucursalModel(suc: suc, desc: 'Sucursal de prueba');
}

Future<void> _pumpRoute(
  WidgetTester tester, {
  required String location,
  required bool totalAccess,
}) async {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/masterdata',
        builder: (_, _) => const Scaffold(body: Text('Masterdata')),
        routes: sucursalesAdminRoutes(),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey('$location-$totalAccess'),
      overrides: [
        masterDataTotalProvider.overrideWith((_) async => totalAccess),
        sucursalesApiProvider.overrideWithValue(_SucursalesApi()),
        sucursalesCrudPermissionProvider.overrideWith(
          (_) async => const EffectiveFrontCrudPermission(
            canRead: true,
            canCreate: true,
            canUpdate: true,
            accesoTotal: true,
          ),
        ),
        sucursalesGestionCrudPermissionProvider.overrideWith(
          (_) async => const EffectiveFrontCrudPermission(
            canRead: true,
            accesoTotal: true,
          ),
        ),
        sucursalesGestionListProvider.overrideWith((_) async => const []),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('direct Sucursales list requires total and loads with total', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await _pumpRoute(
      tester,
      location: '/masterdata/sucursales',
      totalAccess: false,
    );
    expect(find.byType(SucursalesPage), findsNothing);
    expect(find.text('Se requiere acceso total.'), findsOneWidget);

    await _pumpRoute(
      tester,
      location: '/masterdata/sucursales',
      totalAccess: true,
    );
    expect(find.byType(SucursalesPage), findsOneWidget);
  });

  testWidgets('direct create and edit URLs require total access', (
    tester,
  ) async {
    for (final location in [
      '/masterdata/sucursales/new',
      '/masterdata/sucursales/DF01',
    ]) {
      await _pumpRoute(tester, location: location, totalAccess: false);
      expect(find.byType(SucursalFormPage), findsNothing, reason: location);
      expect(find.text('Se requiere acceso total.'), findsOneWidget);

      await _pumpRoute(tester, location: location, totalAccess: true);
      expect(find.byType(SucursalFormPage), findsOneWidget, reason: location);
      expect(find.text('Se requiere acceso total.'), findsNothing);
    }
  });
}
