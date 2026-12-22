import 'package:ioe_app/features/masterdata/access/access_models.dart';

/// CRUD flags gate data operations; role and workflow rules remain separate.
class OrdenesTrabajoCrudPolicy {
  const OrdenesTrabajoCrudPolicy._();

  static bool canRead(EffectiveFrontCrudPermission permission) =>
      permission.canRead;

  static bool canUpdate(EffectiveFrontCrudPermission permission) =>
      permission.canRead && permission.canUpdate;

  static bool canPrepareCambioMerma(EffectiveFrontCrudPermission permission) =>
      permission.canRead && permission.canCreate && permission.canUpdate;

  static bool canApplyCambioMerma(EffectiveFrontCrudPermission permission) =>
      permission.canRead && permission.canUpdate;

  static bool canCancelCambioMerma(EffectiveFrontCrudPermission permission) =>
      permission.canRead && permission.canUpdate && permission.canDelete;

  static bool canFinalizeCambioMerma(EffectiveFrontCrudPermission permission) =>
      permission.canRead &&
      permission.canCreate &&
      permission.canUpdate &&
      permission.canDelete;
}
