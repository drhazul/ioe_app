import '../../operador_caja.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'cotizaciones_api.dart';
import 'cotizaciones_models.dart';

final cotizacionesApiProvider = Provider<CotizacionesApi>(
  (ref) => CotizacionesApi(ref.read(dioProvider)),
);

final cotizacionesCrudProvider = effectiveFrontCrudPermissionProvider(
  const EffectiveFrontCrudQuery(
    frontCode: 'PV_CAJAS',
    backendCode: 'pvctrfolasvr',
  ),
);

final pvCtrOrdsCrudProvider = effectiveFrontCrudPermissionProvider(
  const EffectiveFrontCrudQuery(
    frontCode: 'PV_CAJAS',
    backendCode: 'pvctrords',
  ),
);

final pvTicketLogCrudProvider = effectiveFrontCrudPermissionProvider(
  const EffectiveFrontCrudQuery(
    frontCode: 'PV_CAJAS',
    backendCode: 'pvticketlog',
  ),
);

final cotizacionPuedeActualizarProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  return (await ref.watch(cotizacionesCrudProvider.future)).canUpdate;
});

bool cotizacionEditable(String? estado, bool canUpdate) =>
    canUpdate &&
    const {'PENDIENTE', 'EDITANDO'}.contains(estado?.trim().toUpperCase());

final cotizacionesOperadoresProvider =
    FutureProvider.autoDispose<List<OperadorCaja>>(
      (ref) => ref.watch(cotizacionesApiProvider).fetchOperadores(),
    );

final cotizacionesPanelQueryProvider = StateProvider<CotizacionesPanelQuery>(
  (ref) => const CotizacionesPanelQuery(),
);

final cotizacionesListProvider =
    FutureProvider.autoDispose<List<PvCtrFolAsvrModel>>((ref) async {
      final api = ref.read(cotizacionesApiProvider);
      final query = ref.watch(cotizacionesPanelQueryProvider);
      return api.fetchCotizaciones(
        suc: query.suc,
        opv: query.opv,
        search: query.search,
      );
    });

final cotizacionProvider = FutureProvider.autoDispose
    .family<PvCtrFolAsvrModel, String>((ref, idfol) async {
      final api = ref.read(cotizacionesApiProvider);
      return api.fetchCotizacion(idfol);
    });
