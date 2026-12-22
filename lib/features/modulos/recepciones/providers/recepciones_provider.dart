import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/dio_provider.dart';
import '../../../masterdata/access/access_models.dart';
import '../../../masterdata/access/access_providers.dart';
import '../data/recepciones_api.dart';

const recepcionesCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_REC',
  backendCode: 'recepciones',
);

final recepcionesCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  recepcionesCrudQuery,
);

final recepcionesApiProvider = Provider<RecepcionesApi>((ref) {
  return RecepcionesApi(ref.read(dioProvider));
});
