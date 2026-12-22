import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_providers.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final read in [false, true]) {
      for (final create in [false, true]) {
        testWidgets('Clientes $width con lectura $read y alta $create', (
          tester,
        ) async {
          await tester.binding.setSurfaceSize(Size(width, 760));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var requests = 0;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                pvClientesPermisosProvider.overrideWith(
                  (ref) async => EffectiveFrontCrudPermission(
                    canRead: read,
                    canCreate: create,
                  ),
                ),
                clientesListProvider.overrideWith((ref) async {
                  requests++;
                  return [];
                }),
              ],
              child: const MaterialApp(home: ClientesPage()),
            ),
          );
          await tester.pumpAndSettle();
          expect(requests, read ? 1 : 0);
          expect(
            find.byType(FloatingActionButton),
            read && create ? findsOneWidget : findsNothing,
          );
        });
      }
    }
  }
}
