import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/sugeridos/domain/sugeridos_models.dart';
import 'package:ioe_app/features/modulos/sugeridos/presentation/widgets/orden_compra_detalle_dialog.dart';
import 'package:ioe_app/features/modulos/sugeridos/providers/sugeridos_provider.dart';
import 'package:ioe_app/features/modulos/transferencias/providers/transferencia_provider.dart';

void main() {
  for (final chief in [false, true]) {
    testWidgets('orden rechazada con U y jefatura $chief', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ordenesCompraCrudPermissionProvider.overrideWith(
              (ref) async => const EffectiveFrontCrudPermission(
                canRead: true,
                canUpdate: true,
              ),
            ),
          ],
          child: MaterialApp(
            home: OrdenCompraDetalleDialog(
              doc: _draftOrder(status: 'RECHAZADO', chief: chief),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final expected = chief ? findsOneWidget : findsNothing;
      expect(find.byTooltip('Editar cantidad'), expected);
      expect(find.text('Devolver a sucursal'), expected);
    });
  }

  test('crear orden desde sugeridos exige lectura y alta de órdenes', () {
    expect(canCreatePurchaseOrder(null), isFalse);
    for (final read in [false, true]) {
      for (final create in [false, true]) {
        final permission = EffectiveFrontCrudPermission(
          canRead: read,
          canCreate: create,
        );
        expect(canCreatePurchaseOrder(permission), read && create);
      }
    }
  });

  test(
    'transferencias y sugeridos consultan pares Front/API exactos',
    () async {
      final queries = <EffectiveFrontCrudQuery>[];
      final container = ProviderContainer(
        overrides: [
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            queries.add(query);
            return const EffectiveFrontCrudPermission(canRead: true);
          }),
        ],
      );
      addTearDown(container.dispose);

      final transfer = await container.read(
        transferenciaCrudPermissionProvider.future,
      );
      final reports = await container.read(
        transferenciaReportCrudPermissionProvider.future,
      );
      final calculation = await container.read(
        sugeridosCalculoCrudPermissionProvider.future,
      );
      final orders = await container.read(
        ordenesCompraCrudPermissionProvider.future,
      );

      expect(queries.toSet(), {
        const EffectiveFrontCrudQuery(
          frontCode: 'DAT_JAA_TRAN',
          backendCode: 'transferencias',
        ),
        const EffectiveFrontCrudQuery(
          frontCode: 'DAT_REP_TRAN',
          backendCode: 'transferencias',
        ),
        const EffectiveFrontCrudQuery(
          frontCode: 'DAT_JAA_SUG',
          backendCode: 'sugeridos',
        ),
        const EffectiveFrontCrudQuery(
          frontCode: 'DAT_ORD_COMP',
          backendCode: 'sugeridos',
        ),
      });
      for (final permission in [transfer, reports, calculation, orders]) {
        expect(permission.canRead, isTrue);
        expect(permission.canCreate, isFalse);
        expect(permission.canUpdate, isFalse);
        expect(permission.canDelete, isFalse);
      }
    },
  );

  test('permiso CRUD ausente queda denegado por defecto', () {
    const denied = EffectiveFrontCrudPermission();
    expect(denied.canRead, isFalse);
    expect(denied.canCreate, isFalse);
    expect(denied.canUpdate, isFalse);
    expect(denied.canDelete, isFalse);
  });

  testWidgets('orden de compra solo muestra acciones CRUD autorizadas', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(_PendingStorage()),
        authControllerProvider.overrideWith((ref) => _Auth(ref)),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          expect(query, ordenesCompraCrudQuery);
          return const EffectiveFrontCrudPermission(canRead: true);
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: OrdenCompraDetalleDialog(doc: _draftOrder())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agregar articulo'), findsNothing);
    expect(find.text('Enviar a autorizacion'), findsNothing);
    expect(find.byTooltip('Editar cantidad'), findsNothing);
    expect(find.byTooltip('Eliminar articulo'), findsNothing);
    expect(find.text('Articulo A-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edición habilitada conserva update y oculta create/delete', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(_PendingStorage()),
        authControllerProvider.overrideWith((ref) => _Auth(ref)),
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          expect(query, ordenesCompraCrudQuery);
          return const EffectiveFrontCrudPermission(
            canRead: true,
            canUpdate: true,
          );
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: OrdenCompraDetalleDialog(doc: _draftOrder())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agregar articulo'), findsNothing);
    expect(find.text('Enviar a autorizacion'), findsOneWidget);
    expect(find.byTooltip('Editar cantidad'), findsOneWidget);
    expect(find.byTooltip('Eliminar articulo'), findsNothing);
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

SugeridoOrdenModel _draftOrder({String status = 'ABIERTO', bool chief = false}) => SugeridoOrdenModel(
  nped: 'OC-1',
  suc: 'DF01',
  tipo: 'NORMAL',
  nprov: 1,
  usr: 'TEST',
  impp: 10,
  nart: 1,
  estatus: status,
  inventoryChief: chief,
  sug: false,
  detalleActivo: 1,
  detalle: const [
    SugeridoDetalleModel(
      idped: '1',
      pos: 1,
      art: 'A-1',
      des: 'Articulo A-1',
      cto: 10,
      ctdped: 1,
      uncom: 'PZA',
      ctot: 10,
    ),
  ],
);
