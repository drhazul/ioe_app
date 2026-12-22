import 'dart:async';

import 'package:dio/dio.dart';
import 'package:ioe_app/features/masterdata/deptos/deptos_models.dart';
import 'package:ioe_app/features/masterdata/deptos/deptos_providers.dart';
import 'package:ioe_app/features/masterdata/empresas/empresas_providers.dart';
import 'package:ioe_app/features/masterdata/roles/roles_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/masterdata/users/user_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/users/users_api.dart';
import 'package:ioe_app/features/masterdata/users/users_models.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';
import 'package:ioe_app/features/masterdata/users/users_page.dart';

class FakeUsersApi extends UsersApi {
  FakeUsersApi() : super(Dio());
  int calls = 0;
  final suggestion = Completer<String>();
  @override
  Future<String> fetchNextCajaUsername() {
    calls++;
    return suggestion.future;
  }
  @override
  Future<UserModel> fetchUser(int id) async {
    calls++;
    return UserModel.fromJson({'IDUSUARIO': id, 'USERNAME': 'usuario'});
  }
  @override
  Future<List<UserModel>> fetchAdministrativeUsers() async {
    calls++;
    return [];
  }
}

void main() {
  for (final read in [false, true]) {
    testWidgets('CAJAS conserva nombre manual al salir con R=$read', (tester) async {
      final api = FakeUsersApi();
      await tester.pumpWidget(ProviderScope(overrides: [
        usersApiProvider.overrideWithValue(api),
        usersAdminCapabilityProvider.overrideWith((ref) async => true),
        usersCrudPermissionProvider.overrideWith((ref) async =>
            EffectiveFrontCrudPermission(canRead: read, canCreate: true)),
        empresasListProvider.overrideWith((ref) async => []),
        rolesListProvider.overrideWith((ref) async => []),
        sucursalesListProvider.overrideWith((ref) async => []),
        deptosListProvider.overrideWith((ref) async => const [
          DeptoModel(id: 1, nombre: 'CAJAS', activo: true),
          DeptoModel(id: 2, nombre: 'VENTAS', activo: true),
        ]),
      ], child: const MaterialApp(home: UserFormPage())));
      await tester.pumpAndSettle();
      final field = find.byWidgetPredicate((w) =>
          w is TextField && w.decoration?.labelText == 'Usuario');
      await tester.enterText(field, 'manual');
      final dept = tester.widget<DropdownButtonFormField<int?>>(
          find.byType(DropdownButtonFormField<int?>).first);
      dept.onChanged!(1);
      await tester.pump();
      expect(api.calls, read ? 1 : 0);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      dept.onChanged!(2);
      api.suggestion.complete('12345');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'manual');
    });
  }
  test('sin R no consulta lista administrativa ni detalle', () async {
    final api = FakeUsersApi();
    final container = ProviderContainer(overrides: [
      usersApiProvider.overrideWithValue(api),
      effectiveFrontCrudPermissionProvider(usersCrudQuery).overrideWith(
        (ref) async => const EffectiveFrontCrudPermission(),
      ),
    ]);
    addTearDown(container.dispose);
    await expectLater(container.read(administrativeUsersListProvider.future), throwsStateError);
    await expectLater(container.read(userProvider(7).future), throwsStateError);
    expect(api.calls, 0);
  });

  test('R permite consultar lista administrativa', () async {
    final api = FakeUsersApi();
    final container = ProviderContainer(overrides: [
      usersApiProvider.overrideWithValue(api),
      effectiveFrontCrudPermissionProvider(usersCrudQuery).overrideWith(
        (ref) async => const EffectiveFrontCrudPermission(canRead: true),
      ),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(administrativeUsersListProvider.future), isEmpty);
    expect(api.calls, 1);
  });

  testWidgets('CRUD sin facultad administrativa no habilita escrituras', (tester) async {
    final user = UserModel.fromJson({
      'IDUSUARIO': 7, 'USERNAME': 'usuario', 'MAIL': 'u@example.test',
      'ESTATUS': 'ACTIVO', 'NIVEL': 1, 'IDROL': 2, 'SUC': 'DF01',
    });
    await tester.pumpWidget(ProviderScope(overrides: [
      administrativeUsersListProvider.overrideWith((ref) async => [user]),
      usersAdminCapabilityProvider.overrideWith((ref) async => false),
      effectiveFrontCrudPermissionProvider(usersCrudQuery).overrideWith((ref) async =>
          const EffectiveFrontCrudPermission(canRead: true, canCreate: true, canUpdate: true, canDelete: true)),
    ], child: const MaterialApp(home: UsersPage())));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    final edit = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.edit));
    final remove = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete));
    expect(edit.onPressed, isNull);
    expect(remove.onPressed, isNull);
  });

  testWidgets('administrador con CRUD ve acciones habilitadas', (tester) async {
    final user = UserModel.fromJson({
      'IDUSUARIO': 7, 'USERNAME': 'usuario', 'MAIL': 'u@example.test',
      'ESTATUS': 'ACTIVO', 'NIVEL': 1, 'IDROL': 2, 'SUC': 'DF01',
    });
    await tester.pumpWidget(ProviderScope(overrides: [
      administrativeUsersListProvider.overrideWith((ref) async => [user]),
      usersAdminCapabilityProvider.overrideWith((ref) async => true),
      effectiveFrontCrudPermissionProvider(usersCrudQuery).overrideWith((ref) async =>
          const EffectiveFrontCrudPermission(canRead: true, canCreate: true, canUpdate: true, canDelete: true)),
    ], child: const MaterialApp(home: UsersPage())));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.edit)).onPressed, isNotNull);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete)).onPressed, isNotNull);
  });
}
