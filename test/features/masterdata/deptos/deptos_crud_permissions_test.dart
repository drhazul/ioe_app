import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/masterdata_page.dart';
import 'package:ioe_app/features/masterdata/datos_maestros/configuracion_maestra_api.dart';
import 'package:ioe_app/features/masterdata/datos_maestros/configuracion_maestra_models.dart';
import 'package:ioe_app/features/masterdata/datos_maestros/datos_maestros_screen.dart';
import 'package:ioe_app/features/masterdata/datos_maestros/master_data_notifier.dart';
import 'package:ioe_app/features/masterdata/deptos/depto_form_page.dart';
import 'package:ioe_app/features/masterdata/deptos/deptos_api.dart';
import 'package:ioe_app/features/masterdata/deptos/deptos_models.dart';
import 'package:ioe_app/features/masterdata/deptos/deptos_page.dart';
import 'package:ioe_app/features/masterdata/deptos/deptos_providers.dart';
import 'package:ioe_app/features/masterdata/roles/roles_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_page.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';

class FakeDeptosApi extends DeptosApi {
  FakeDeptosApi() : super(Dio());

  int listCalls = 0;
  int detailCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  int legacyCreateCalls = 0;
  int legacyUpdateCalls = 0;
  int legacyDeleteCalls = 0;

  @override
  Future<DeptoModel> createDepto(Map<String, dynamic> payload) async {
    legacyCreateCalls++;
    return const DeptoModel(id: 2, nombre: 'Nuevo', activo: true);
  }

  @override
  Future<DeptoModel> updateDepto(int id, Map<String, dynamic> payload) async {
    legacyUpdateCalls++;
    return const DeptoModel(id: 1, nombre: 'Ventas', activo: true);
  }

  @override
  Future<void> deleteDepto(int id) async {
    legacyDeleteCalls++;
  }

  @override
  Future<List<DeptoModel>> fetchAdminDeptos({
    String? nombre,
    bool? activo,
  }) async {
    listCalls++;
    return const [DeptoModel(id: 1, nombre: 'Ventas', activo: true)];
  }

  @override
  Future<DeptoModel> fetchAdminDepto(int id) async {
    detailCalls++;
    return const DeptoModel(id: 1, nombre: 'Ventas', activo: true);
  }

  @override
  Future<DeptoModel> createAdminDepto(Map<String, dynamic> payload) async {
    createCalls++;
    return const DeptoModel(id: 2, nombre: 'Nuevo', activo: true);
  }

  @override
  Future<DeptoModel> updateAdminDepto(
    int id,
    Map<String, dynamic> payload,
  ) async {
    updateCalls++;
    return const DeptoModel(id: 1, nombre: 'Ventas', activo: true);
  }

  @override
  Future<void> deleteAdminDepto(int id) async {
    deleteCalls++;
  }
}

class FakeConfiguracionMaestraApi extends ConfiguracionMaestraApi {
  FakeConfiguracionMaestraApi() : super(Dio());

  @override
  Future<ConfiguracionMaestraModel> fetchConfiguracionMaestra() async {
    return ConfiguracionMaestraModel.empty();
  }
}

Future<void> pumpDatosMaestros(
  WidgetTester tester, {
  required FakeDeptosApi api,
  required EffectiveFrontCrudPermission permission,
  bool totalAccess = true,
  EffectiveFrontCrudPermission sucursalesPermission =
      const EffectiveFrontCrudPermission(),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deptosApiProvider.overrideWithValue(api),
        deptosListProvider.overrideWith(
          (ref) async => const [
            DeptoModel(id: 1, nombre: 'Ventas', activo: true),
          ],
        ),
        rolesListProvider.overrideWith((ref) async => const []),
        sucursalesGestionListProvider.overrideWith((ref) async => const []),
        sucursalesGestionCrudPermissionProvider.overrideWith(
          (ref) async => sucursalesPermission,
        ),
        masterDataTotalProvider.overrideWith((ref) async => totalAccess),
        configuracionMaestraApiProvider.overrideWithValue(
          FakeConfiguracionMaestraApi(),
        ),
        effectiveFrontCrudPermissionProvider(
          deptosCrudQuery,
        ).overrideWith((ref) async => permission),
      ],
      child: const MaterialApp(home: DatosMaestrosScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Datos Maestros no consulta Roles sin acceso total', (
    tester,
  ) async {
    var roleListCalls = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deptosApiProvider.overrideWithValue(FakeDeptosApi()),
          deptosListProvider.overrideWith(
            (ref) async => const [
              DeptoModel(id: 1, nombre: 'Ventas', activo: true),
            ],
          ),
          adminDeptosListProvider.overrideWith(
            (ref) async => const [
              DeptoModel(id: 1, nombre: 'Ventas', activo: true),
            ],
          ),
          effectiveFrontCrudPermissionProvider(deptosCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
          rolesListProvider.overrideWith((ref) async {
            roleListCalls++;
            return const [];
          }),
          sucursalesGestionListProvider.overrideWith((ref) async => const []),
          sucursalesGestionCrudPermissionProvider.overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(),
          ),
          masterDataTotalProvider.overrideWith((ref) async => false),
          configuracionMaestraApiProvider.overrideWithValue(
            FakeConfiguracionMaestraApi(),
          ),
        ],
        child: const MaterialApp(home: DatosMaestrosScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(roleListCalls, 0);
    expect(
      find.text('Se requiere ACCESO_TOTAL para consultar cargos.'),
      findsOneWidget,
    );

    await tester.tap(find.byType(Tab).last);
    await tester.pumpAndSettle();
    expect(roleListCalls, 0);
    expect(
      find.text('Se requiere ACCESO_TOTAL para consultar cargos.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Sucursales maintenance tab is gated without total and other tabs remain',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpDatosMaestros(
        tester,
        api: FakeDeptosApi(),
        permission: const EffectiveFrontCrudPermission(canRead: true),
        totalAccess: false,
      );

      expect(find.text('Configuración'), findsOneWidget);
      expect(find.text('Sucursales'), findsOneWidget);
      expect(find.text('Departamentos'), findsWidgets);
      await tester.tap(find.text('Sucursales'));
      await tester.pumpAndSettle();

      expect(
        find.text('Se requiere acceso total para administrar sucursales.'),
        findsOneWidget,
      );
      expect(find.byType(SucursalesPage), findsNothing);
    },
  );

  testWidgets('Sucursales maintenance tab works with total access', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpDatosMaestros(
      tester,
      api: FakeDeptosApi(),
      permission: const EffectiveFrontCrudPermission(canRead: true),
      totalAccess: true,
      sucursalesPermission: const EffectiveFrontCrudPermission(
        canRead: true,
        accesoTotal: true,
      ),
    );

    await tester.tap(find.text('Sucursales'));
    await tester.pumpAndSettle();

    expect(find.byType(SucursalesPage), findsOneWidget);
    expect(
      find.text('Se requiere acceso total para administrar sucursales.'),
      findsNothing,
    );
  });

  test('sin R el provider administrativo no consulta API', () async {
    final api = FakeDeptosApi();
    final container = ProviderContainer(
      overrides: [
        deptosApiProvider.overrideWithValue(api),
        effectiveFrontCrudPermissionProvider(
          deptosCrudQuery,
        ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(adminDeptosListProvider.future),
      throwsStateError,
    );
    expect(api.listCalls, 0);
  });

  test('el selector usa API canónica deptos con R efectivo', () async {
    final api = FakeDeptosApi();
    final container = ProviderContainer(
      overrides: [
        deptosApiProvider.overrideWithValue(api),
        effectiveFrontCrudPermissionProvider(
          deptosCrudQuery,
        ).overrideWith(
          (ref) async => const EffectiveFrontCrudPermission(canRead: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    final rows = await container.read(deptosListProvider.future);

    expect(rows, hasLength(1));
    expect(api.listCalls, 1);
  });

  test('el selector sin R no llama a endpoints legacy', () async {
    final api = FakeDeptosApi();
    final container = ProviderContainer(
      overrides: [
        deptosApiProvider.overrideWithValue(api),
        effectiveFrontCrudPermissionProvider(
          deptosCrudQuery,
        ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(deptosListProvider.future),
      throwsStateError,
    );
    expect(api.listCalls, 0);
  });

  testWidgets('solo lectura muestra lista y oculta alta, edición y borrado', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminDeptosListProvider.overrideWith(
            (ref) async => const [
              DeptoModel(id: 1, nombre: 'Ventas', activo: true),
            ],
          ),
          effectiveFrontCrudPermissionProvider(deptosCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(home: DeptosPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ventas'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.delete), findsNothing);
  });

  testWidgets('CRUD completo muestra acciones disponibles', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminDeptosListProvider.overrideWith(
            (ref) async => const [
              DeptoModel(id: 1, nombre: 'Ventas', activo: true),
            ],
          ),
          effectiveFrontCrudPermissionProvider(deptosCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canRead: true,
              canCreate: true,
              canUpdate: true,
              canDelete: true,
            ),
          ),
        ],
        child: const MaterialApp(home: DeptosPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsOneWidget);
  });

  testWidgets(
    'pestaña sin R no muestra el catálogo compartido y conserva alta con C',
    (tester) async {
      final api = FakeDeptosApi();
      await pumpDatosMaestros(
        tester,
        api: api,
        permission: const EffectiveFrontCrudPermission(canCreate: true),
      );
      await tester.tap(find.byType(Tab).at(2));
      await tester.pumpAndSettle();
      expect(find.text('Ventas'), findsNothing);
      expect(
        find.text('Sin permiso de lectura para departamentos.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(api.listCalls, 0);
    },
  );

  testWidgets('Datos Maestros oculta CUD sin permisos en ambas superficies', (
    tester,
  ) async {
    await pumpDatosMaestros(
      tester,
      api: FakeDeptosApi(),
      permission: const EffectiveFrontCrudPermission(canRead: true),
    );

    final inlineChip = tester.widget<Chip>(find.byType(Chip).first);
    expect(inlineChip.onDeleted, isNull);

    await tester.tap(find.byType(Tab).at(2));
    await tester.pumpAndSettle();

    expect(find.text('Ventas'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.delete), findsNothing);
  });

  testWidgets('ambas superficies usan endpoints admin para CUD permitido', (
    tester,
  ) async {
    final api = FakeDeptosApi();
    await pumpDatosMaestros(
      tester,
      api: api,
      permission: const EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: true,
        canUpdate: true,
        canDelete: true,
      ),
    );

    // Configuración inline: C y D.
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Operaciones');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(api.createCalls, 1);
    expect(api.legacyCreateCalls, 0);

    await tester.tap(find.byIcon(Icons.cancel).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(api.deleteCalls, 1);
    expect(api.legacyDeleteCalls, 0);

    // Pestaña Departamentos: U y D.
    await tester.tap(find.byType(Tab).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Ventas Norte');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(api.updateCalls, 1);
    expect(api.legacyUpdateCalls, 0);

    await tester.tap(find.byIcon(Icons.delete).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(api.deleteCalls, 2);
    expect(api.legacyDeleteCalls, 0);
  });

  testWidgets('edición directa sin U no carga departamento', (tester) async {
    final api = FakeDeptosApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deptosApiProvider.overrideWithValue(api),
          effectiveFrontCrudPermissionProvider(deptosCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canRead: true),
          ),
        ],
        child: const MaterialApp(home: DeptoFormPage(deptoId: 1)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No tienes permiso para esta operación.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(api.detailCalls, 0);
  });

  testWidgets('alta directa requiere C pero no requiere R', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider(deptosCrudQuery).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(canCreate: true),
          ),
        ],
        child: const MaterialApp(home: DeptoFormPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('No tienes permiso para esta operación.'), findsNothing);
  });
}
