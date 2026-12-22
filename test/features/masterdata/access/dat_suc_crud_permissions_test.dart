import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursal_form_page.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_page.dart';

void main() {
  for (final read in [false, true]) {
    testWidgets(
      'edición requiere R y U antes de pedir detalle: lectura $read',
      (tester) async {
        var calls = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sucursalesApiProvider.overrideWith((ref) {
                calls++;
                throw StateError('lectura inesperada');
              }),
              effectiveFrontCrudPermissionProvider(
                sucursalesCrudQuery,
              ).overrideWith(
                (ref) async => EffectiveFrontCrudPermission(
                  canRead: read,
                  canUpdate: !read,
                ),
              ),
            ],
            child: const MaterialApp(home: SucursalFormPage(suc: 'DF01')),
          ),
        );
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(
          find.textContaining('Se requiere lectura y actualización'),
          findsOneWidget,
        );
      },
    );
  }

  for (final allowed in [false, true]) {
    testWidgets(
      'crear sucursal ${allowed ? 'habilitado' : 'bloqueado'} por C',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              effectiveFrontCrudPermissionProvider(
                sucursalesCrudQuery,
              ).overrideWith(
                (ref) async => EffectiveFrontCrudPermission(canCreate: allowed),
              ),
            ],
            child: const MaterialApp(home: SucursalFormPage()),
          ),
        );
        await tester.pumpAndSettle();
        final button = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Guardar'),
        );
        expect(button.onPressed == null, !allowed);
      },
    );
  }
  testWidgets('gestión de sucursales deshabilita alta sin C', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sucursalesGestionListProvider.overrideWith((ref) async => []),
          effectiveFrontCrudPermissionProvider(
            sucursalesGestionCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(home: SucursalesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Agregar'),
          )
          .onPressed,
      isNull,
    );
  });
}
