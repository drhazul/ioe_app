import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_form_page.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_page.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_providers.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'dat_form_admin_permissions_test.dart' show FakeFormsApi;

void main() {
  testWidgets(
    'enlace anterior con R usa el catálogo administrativo protegido',
    (tester) async {
      final api = FakeFormsApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            datFormApiProvider.overrideWithValue(api),
            masterDataTotalProvider.overrideWith((ref) async => true),
            effectiveFrontCrudPermissionProvider(
              datFormAdminCrudQuery,
            ).overrideWith(
              (ref) async => const EffectiveFrontCrudPermission(
                canRead: true,
                canUpdate: true,
                accesoTotal: true,
              ),
            ),
          ],
          child: const MaterialApp(home: TotalAccessPage(DatFormPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.lists, 1);
      expect(api.legacyLists, 0);
    },
  );
  testWidgets('usuario sin acceso total no consulta el catálogo directo', (
    tester,
  ) async {
    final api = FakeFormsApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          datFormApiProvider.overrideWithValue(api),
          masterDataTotalProvider.overrideWith((ref) async => false),
          effectiveFrontCrudPermissionProvider(
            datFormAdminCrudQuery,
          ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
        ],
        child: const MaterialApp(home: TotalAccessPage(DatFormPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.legacyLists, 0);
    expect(api.lists, 0);
    expect(find.text('Se requiere acceso total.'), findsOneWidget);
    expect(api.legacyCreates, 0);
  });
  testWidgets(
    'acceso total conserva lectura directa si falla el proveedor CRUD',
    (tester) async {
      final api = FakeFormsApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            datFormApiProvider.overrideWithValue(api),
            masterDataTotalProvider.overrideWith((ref) async => true),
            effectiveFrontCrudPermissionProvider(
              datFormAdminCrudQuery,
            ).overrideWith(
              (ref) async => throw StateError('permisos no disponibles'),
            ),
          ],
          child: const MaterialApp(home: TotalAccessPage(DatFormPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.legacyLists, 1);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.textContaining('permisos no disponibles'), findsNothing);
    },
  );
  testWidgets('legacy deniega formulario directo sin C', (tester) async {
    final api = FakeFormsApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          datFormApiProvider.overrideWithValue(api),
          effectiveFrontCrudPermissionProvider(
            datFormAdminCrudQuery,
          ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
        ],
        child: const MaterialApp(home: DatFormFormPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sin permiso para esta operación'),
      findsOneWidget,
    );
    expect(find.text('Guardar'), findsNothing);
    expect(api.legacyCreates, 0);
  });
}
