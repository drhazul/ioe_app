import '../../operador_caja.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'devoluciones_api.dart';
import 'devoluciones_models.dart';

final devolucionesApiProvider = Provider<DevolucionesApi>(
  (ref) => DevolucionesApi(ref.read(dioProvider)),
);

final devolucionesCrudProvider = effectiveFrontCrudPermissionProvider(
  const EffectiveFrontCrudQuery(
    frontCode: 'PV_CAJAS',
    backendCode: 'pv-devoluciones',
  ),
);

final devolucionesPuedeActualizarProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  return (await ref.watch(devolucionesCrudProvider.future)).canUpdate;
});

final devolucionesOperadoresProvider =
    FutureProvider.autoDispose<List<OperadorCaja>>(
      (ref) => ref.watch(devolucionesApiProvider).fetchOperadores(),
    );

final devolucionesPanelProvider = FutureProvider.autoDispose
    .family<List<DevolucionPanelItem>, DevolucionesPanelQuery>((
      ref,
      query,
    ) async {
      final api = ref.read(devolucionesApiProvider);
      return api.fetchPanel(
        suc: query.suc,
        opv: query.opv,
        search: query.search,
      );
    });

final devolucionDetalleProvider = FutureProvider.autoDispose
    .family<DevolucionDetalleResponse, String>((ref, idfolDev) async {
      final api = ref.read(devolucionesApiProvider);
      return api.fetchDetalle(idfolDev.trim());
    });

final devolucionDetallePreparadoProvider = FutureProvider.autoDispose
    .family<DevolucionDetallePreparadoResponse, String>((ref, idfolDev) async {
      final api = ref.read(devolucionesApiProvider);
      return api.prepararDetalle(idfolDev.trim());
    });

final devolucionSelectedLineIdsProvider = StateProvider.autoDispose
    .family<Set<String>, String>((ref, idfolDev) => <String>{});
