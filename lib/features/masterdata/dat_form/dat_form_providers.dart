import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'dat_form_api.dart';
import 'dat_form_models.dart';
import '../access/access_providers.dart';
import '../access/access_models.dart';

const datFormAdminCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'ADMIN_DAT_FORM',
  backendCode: 'dat-form',
);

final datFormAdminCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  datFormAdminCrudQuery,
);

final datFormApiProvider = Provider<DatFormApi>(
  (ref) => DatFormApi(ref.read(dioProvider)),
);

final adminDatFormListProvider = FutureProvider.autoDispose<List<DatFormModel>>(
  (ref) async {
    final permissions = await ref.watch(
      datFormAdminCrudPermissionProvider.future,
    );
    if (!permissions.canRead) {
      throw StateError('Sin permiso de lectura para formas de pago.');
    }
    return ref.read(datFormApiProvider).fetchAdminDatForms();
  },
);

final datFormListProvider = FutureProvider.autoDispose<List<DatFormModel>>((
  ref,
) async {
  final api = ref.read(datFormApiProvider);
  return api.fetchDatForms(includeInactive: true);
});

final datFormProvider = FutureProvider.autoDispose.family<DatFormModel, int>((
  ref,
  idform,
) async {
  final api = ref.read(datFormApiProvider);
  return api.fetchDatForm(idform);
});
