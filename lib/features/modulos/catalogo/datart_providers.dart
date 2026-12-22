import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';

import 'datart_api.dart';

const datArtCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAA_CAT',
  backendCode: 'datart',
);

final datArtCatalogApiProvider = Provider<DatArtApi>(
  (ref) => DatArtApi(ref.read(dioProvider), catalogScope: true),
);

final datArtConsumerApiProvider = Provider.family<DatArtApi, String>(
  (ref, front) => DatArtApi(ref.read(dioProvider), readFront: front),
);
