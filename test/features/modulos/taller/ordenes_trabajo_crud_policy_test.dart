import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_crud_policy.dart';

void main() {
  test('R-only keeps inspection and blocks every Cambio/Merma mutation', () {
    const permission = EffectiveFrontCrudPermission(canRead: true);

    expect(OrdenesTrabajoCrudPolicy.canRead(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canPrepareCambioMerma(permission), isFalse);
    expect(OrdenesTrabajoCrudPolicy.canApplyCambioMerma(permission), isFalse);
    expect(OrdenesTrabajoCrudPolicy.canCancelCambioMerma(permission), isFalse);
    expect(
      OrdenesTrabajoCrudPolicy.canFinalizeCambioMerma(permission),
      isFalse,
    );
  });

  test('R+U enables detail edits, applying, and retrabajo only', () {
    const permission = EffectiveFrontCrudPermission(
      canRead: true,
      canUpdate: true,
    );

    expect(OrdenesTrabajoCrudPolicy.canUpdate(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canPrepareCambioMerma(permission), isFalse);
    expect(OrdenesTrabajoCrudPolicy.canApplyCambioMerma(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canCancelCambioMerma(permission), isFalse);
    expect(
      OrdenesTrabajoCrudPolicy.canFinalizeCambioMerma(permission),
      isFalse,
    );
  });

  test('R+C+U prepares and requests; cancellation and finalization need D', () {
    const permission = EffectiveFrontCrudPermission(
      canRead: true,
      canCreate: true,
      canUpdate: true,
    );

    expect(OrdenesTrabajoCrudPolicy.canPrepareCambioMerma(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canCancelCambioMerma(permission), isFalse);
    expect(
      OrdenesTrabajoCrudPolicy.canFinalizeCambioMerma(permission),
      isFalse,
    );
  });

  test('full CRUD enables cancellation and final approval', () {
    const permission = EffectiveFrontCrudPermission(
      canRead: true,
      canCreate: true,
      canUpdate: true,
      canDelete: true,
    );

    expect(OrdenesTrabajoCrudPolicy.canPrepareCambioMerma(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canApplyCambioMerma(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canCancelCambioMerma(permission), isTrue);
    expect(OrdenesTrabajoCrudPolicy.canFinalizeCambioMerma(permission), isTrue);
  });
}
