import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/home/home_page.dart';
import 'package:ioe_app/features/home/home_models.dart';
import 'package:ioe_app/features/home/home_providers.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('refrescar Inicio actualiza también el CRUD observado', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var granted = true;
    final container = ProviderContainer(
      overrides: [
        homeModulesProvider.overrideWith(
          (ref) async => const HomeModulesResponse(
            roleId: 1,
            accesoTotal: false,
            modulos: [],
          ),
        ),
        effectiveFrontCrudPermissionProvider.overrideWith(
          (ref, query) async => EffectiveFrontCrudPermission(canRead: granted),
        ),
      ],
    );
    addTearDown(container.dispose);
    final permission = effectiveFrontCrudPermissionProvider(
      const EffectiveFrontCrudQuery(
        frontCode: 'MOD_VENTAS',
        backendCode: 'MOD_VENTAS',
      ),
    );
    final listener = container.listen(permission, (_, _) {});
    addTearDown(listener.close);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HomePage()),
      ),
    );
    expect((await container.read(permission.future)).canRead, isTrue);
    granted = false;
    await tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
    expect((await container.read(permission.future)).canRead, isFalse);
  });

  testWidgets('Home usa localizaciones Material de la aplicación', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: HomePage())));
    await tester.pump();
    expect(find.text('IOE - Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
