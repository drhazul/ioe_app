import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_api.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_form_page.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_models.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_page.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_providers.dart';

class FakeFormsApi extends DatFormApi {
  FakeFormsApi() : super(Dio());
  int lists = 0;
  int details = 0;
  int legacyLists = 0;
  int adminDeletes = 0;
  int legacyDeletes = 0;
  int adminCreates = 0;
  int legacyCreates = 0;
  @override
  Future<DatFormModel> createAdminDatForm(Map<String, dynamic> payload) async {
    adminCreates++;
    return const DatFormModel(
      idform: 1,
      aspel: null,
      form: 'EF',
      nom: '',
      estado: true,
    );
  }

  @override
  Future<DatFormModel> createDatForm(Map<String, dynamic> payload) async {
    legacyCreates++;
    return const DatFormModel(
      idform: 1,
      aspel: null,
      form: 'EF',
      nom: '',
      estado: true,
    );
  }

  @override
  Future<void> deleteAdminDatForm(int idform) async {
    adminDeletes++;
  }

  @override
  Future<void> deleteDatForm(int idform) async {
    legacyDeletes++;
  }

  @override
  Future<DatFormModel> fetchAdminDatForm(int idform) async {
    details++;
    return const DatFormModel(
      idform: 1,
      aspel: 1,
      form: 'EF',
      nom: 'Efectivo',
      estado: true,
    );
  }

  @override
  Future<List<DatFormModel>> fetchAdminDatForms({
    bool includeInactive = true,
  }) async {
    lists++;
    return [
      const DatFormModel(
        idform: 1,
        aspel: 1,
        form: 'EF',
        nom: 'Efectivo',
        estado: true,
      ),
    ];
  }

  @override
  Future<List<DatFormModel>> fetchDatForms({
    String? form,
    String? nom,
    bool includeInactive = true,
    bool? estado,
  }) async {
    legacyLists++;
    return [];
  }
}

void main() {
  testWidgets('C crea por API administrativa y no usa la API histórica', (
    tester,
  ) async {
    final api = FakeFormsApi();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Inicio')),
          routes: [
            GoRoute(
              path: 'new',
              builder: (_, _) => const DatFormFormPage(admin: true),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          datFormApiProvider.overrideWithValue(api),
          effectiveFrontCrudPermissionProvider(
            datFormAdminCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canCreate: true),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/new');
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'FORM'), 'EF');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(api.adminCreates, 1);
    expect(api.legacyCreates, 0);
  });
  Future<void> showPage(
    WidgetTester tester,
    FakeFormsApi api,
    EffectiveFrontCrudPermission permission,
    Widget page,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          datFormApiProvider.overrideWithValue(api),
          effectiveFrontCrudPermissionProvider(
            datFormAdminCrudQuery,
          ).overrideWith((ref) async => permission),
        ],
        child: MaterialApp(home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sin R no consulta catálogo administrativo ni legado', (
    tester,
  ) async {
    final api = FakeFormsApi();
    await showPage(
      tester,
      api,
      const EffectiveFrontCrudPermission(),
      const DatFormPage(admin: true),
    );
    expect(
      find.text('No tienes permiso de lectura para formas de pago.'),
      findsOneWidget,
    );
    expect(api.lists, 0);
    expect(api.legacyLists, 0);
  });
  testWidgets('R permite consulta y deshabilita escritura', (tester) async {
    final api = FakeFormsApi();
    await showPage(
      tester,
      api,
      const EffectiveFrontCrudPermission(canRead: true),
      const DatFormPage(admin: true),
    );
    expect(api.lists, 1);
    expect(api.legacyLists, 0);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.edit))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete))
          .onPressed,
      isNull,
    );
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
  });
  testWidgets('R y D permiten borrar solo por la ruta administrativa', (
    tester,
  ) async {
    final api = FakeFormsApi();
    await showPage(
      tester,
      api,
      const EffectiveFrontCrudPermission(canRead: true, canDelete: true),
      const DatFormPage(admin: true),
    );
    await tester.tap(find.widgetWithIcon(IconButton, Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(api.adminDeletes, 1);
    expect(api.legacyDeletes, 0);
  });
  testWidgets('formulario directo sin C deniega creación', (tester) async {
    final api = FakeFormsApi();
    await showPage(
      tester,
      api,
      const EffectiveFrontCrudPermission(canRead: true),
      const DatFormFormPage(admin: true),
    );
    expect(
      find.textContaining('Sin permiso para esta operación'),
      findsOneWidget,
    );
    expect(find.text('Guardar'), findsNothing);
  });
  testWidgets(
    'formulario directo sin U deniega edición antes de leer detalle',
    (tester) async {
      final api = FakeFormsApi();
      await showPage(
        tester,
        api,
        const EffectiveFrontCrudPermission(canRead: true),
        const DatFormFormPage(admin: true, idform: 1),
      );
      expect(
        find.textContaining('Sin permiso para esta operación'),
        findsOneWidget,
      );
      expect(api.details, 0);
      expect(find.text('Guardar'), findsNothing);
    },
  );
}
