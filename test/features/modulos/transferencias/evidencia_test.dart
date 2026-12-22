import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/transferencias/domain/transferencia_models.dart';
import 'package:ioe_app/features/modulos/transferencias/presentation/pages/transferencia_detail_page.dart';
import 'package:ioe_app/features/modulos/transferencias/providers/transferencia_provider.dart';

class _Auth extends AuthController {
  _Auth(super.ref) {
    state = const AuthState(
      isLoading: false,
      isAuthenticated: true,
      userId: 1,
      username: 'TEST',
      suc: 'DF01',
      roleId: 12,
      mustChangePassword: false,
    );
  }
}

class _Storage extends Storage {
  @override
  Future<Set<String>> getTransferSeenNotificationKeys(String scope) async => {};
  @override
  Future<void> saveTransferSeenNotificationKeys(
    String scope,
    Iterable<String> keys,
  ) async {}
}

void main() {
  for (final (report, create, update) in [
    (false, true, false),
    (false, false, true),
    (true, true, true),
  ]) {
    testWidgets('Foto de transferencia reporte=$report C=$create U=$update', (
      tester,
    ) async {
      final doc = TransferenciaDocModel.fromJson({
        'doc': 'T1',
        'sucSal': 'DF01',
        'sucEnt': 'DF02',
        'estatus': 'PREPARACION',
      });
      final permission = EffectiveFrontCrudPermission(
        canRead: true,
        canCreate: create,
        canUpdate: update,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) => _Auth(ref)),
            storageProvider.overrideWithValue(_Storage()),
            (report
                    ? transferenciaReportCrudPermissionProvider
                    : transferenciaCrudPermissionProvider)
                .overrideWith((ref) async => permission),
            (report
                    ? transferenciaReporteDetalleProvider('T1')
                    : transferenciaDetalleProvider('T1'))
                .overrideWith((ref) async => doc),
          ],
          child: MaterialApp(
            home: TransferenciaDetailPage(doc: 'T1', reportMode: report),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Adjuntar foto'),
        create && !report ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Enviar a tránsito'),
        update && !report ? findsOneWidget : findsNothing,
      );
      if (report) expect(find.text('Ver evidencia'), findsOneWidget);
    });
  }
}
