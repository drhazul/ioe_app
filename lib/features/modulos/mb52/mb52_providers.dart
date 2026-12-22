import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';

import 'mb52_api.dart';
import 'mb52_models.dart';

final mb52ApiProvider = Provider<Mb52Api>(
  (ref) => Mb52Api(ref.read(dioProvider)),
);

final mb52FiltrosProvider = StateProvider<Mb52Filtros>(
  (ref) => const Mb52Filtros(),
);

final mb52SelectedSucsProvider = StateProvider.autoDispose<List<String>>(
  (ref) => const [],
);
final mb52SelectedArtsProvider = StateProvider<List<String>>((ref) => const []);
final mb52SelectedAlmacenesProvider = StateProvider<List<String>>(
  (ref) => const [],
);

final mb52ReadAccessProvider = FutureProvider.autoDispose<bool>((ref) async {
  const query = EffectiveFrontCrudQuery(
    frontCode: 'DAT_JAA_MB52',
    backendCode: 'datmb52',
  );
  final permission = await ref.watch(
    effectiveFrontCrudPermissionProvider(query).future,
  );
  return permission.canRead;
});

Future<void> _requireMb52Read(Ref ref) async {
  if (!await ref.watch(mb52ReadAccessProvider.future)) {
    throw Exception('No tienes permiso de lectura para MB52.');
  }
}

final mb52AlmacenCatalogProvider =
    FutureProvider.autoDispose<List<DatAlmacenModel>>((ref) async {
      await _requireMb52Read(ref);
      final api = ref.read(mb52ApiProvider);
      return api.getAlmacenes();
    });

final mb52ResumenProvider = FutureProvider.autoDispose
    .family<List<DatMb52ResumenModel>, Mb52Filtros>((ref, filtros) async {
      await _requireMb52Read(ref);
      final api = ref.read(mb52ApiProvider);
      return api.fetchResumen(filtros);
    });

final mb52SucursalesProvider = FutureProvider.autoDispose<List<SucursalModel>>((
  ref,
) async {
  await _requireMb52Read(ref);
  final api = ref.read(mb52ApiProvider);
  return api.getSucursales();
});
