import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';

import 'mb51_api.dart';
import 'mb51_models.dart';

final mb51ApiProvider = Provider<Mb51Api>(
  (ref) => Mb51Api(ref.read(dioProvider)),
);

final mb51FiltrosProvider = StateProvider<Mb51Filtros>(
  (ref) => const Mb51Filtros(),
);

final mb51SelectedSucsProvider = StateProvider.autoDispose<List<String>>(
  (ref) => const [],
);
final mb51SelectedArtsProvider = StateProvider<List<String>>((ref) => const []);
final mb51SelectedAlmacenesProvider = StateProvider<List<String>>(
  (ref) => const [],
);
final mb51SelectedClsmsProvider = StateProvider<List<double>>(
  (ref) => const [],
);

final mb51ReadAccessProvider = FutureProvider.autoDispose<bool>((ref) async {
  const query = EffectiveFrontCrudQuery(
    frontCode: 'DAT_JAA_MB51',
    backendCode: 'datmb51',
  );
  final permission = await ref.watch(
    effectiveFrontCrudPermissionProvider(query).future,
  );
  return permission.canRead;
});

Future<void> _requireMb51Read(Ref ref) async {
  if (!await ref.watch(mb51ReadAccessProvider.future)) {
    throw Exception('No tienes permiso de lectura para MB51.');
  }
}

final almacenCatalogProvider =
    FutureProvider.autoDispose<List<DatAlmacenModel>>((ref) async {
      await _requireMb51Read(ref);
      final api = ref.read(mb51ApiProvider);
      return api.getAlmacenes();
    });

final cmovCatalogProvider = FutureProvider.autoDispose<List<DatCmovModel>>((
  ref,
) async {
  await _requireMb51Read(ref);
  final api = ref.read(mb51ApiProvider);
  return api.getClasesMovimiento();
});

final mb51SearchProvider = FutureProvider.autoDispose
    .family<Mb51SearchResult, Mb51Filtros>((ref, filtros) async {
      await _requireMb51Read(ref);
      final api = ref.read(mb51ApiProvider);
      return api.searchMb51(filtros);
    });

final mb51SucursalesProvider = FutureProvider.autoDispose<List<SucursalModel>>((
  ref,
) async {
  await _requireMb51Read(ref);
  final api = ref.read(mb51ApiProvider);
  return api.getSucursales();
});
