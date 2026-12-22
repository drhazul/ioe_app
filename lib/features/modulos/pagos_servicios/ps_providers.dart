import '../operador_caja.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'ps_api.dart';
import 'ps_models.dart';

final psApiProvider = Provider<PsApi>((ref) {
  ref.watch(
    authControllerProvider.select(
      (s) => (s.userId, s.roleId, s.suc, s.isAuthenticated),
    ),
  );
  return PsApi(ref.watch(dioProvider));
});

final psOperadoresAltaProvider = FutureProvider.autoDispose<List<OperadorCaja>>((ref) async {
  final flags = await ref.watch(psCrudProvider.future);
  if (!flags.canRead || !flags.canCreate) {
    throw StateError('Sin permiso de alta de Pago de Servicios');
  }
  return ref.watch(psApiProvider).fetchOperadoresAlta();
});

final psPanelQueryProvider = StateProvider<PsPanelQuery>(
  (ref) => const PsPanelQuery(),
);

final psFoliosProvider = FutureProvider.autoDispose<List<PsFolioItem>>((
  ref,
) async {
  final api = ref.watch(psApiProvider);
  final query = ref.watch(psPanelQueryProvider);
  final folios = await api.fetchFolios(
    suc: query.suc,
    opv: query.opv,
    esta: 'ALL',
    search: query.search,
  );
  const estadosPermitidos = {'PENDIENTE', 'EDITANDO', 'PAGADO'};
  final opvNorm = _normalizeOpvValue(query.opv);
  return folios
      .where((folio) {
        final estadoValido = estadosPermitidos.contains(
          (folio.esta ?? '').trim().toUpperCase(),
        );
        if (!estadoValido) return false;
        if (opvNorm.isEmpty) return true;
        final folioOpv = _normalizeOpvValue(folio.opv);
        final folioOpvm = _normalizeOpvValue(folio.opvm);
        return folioOpv == opvNorm || folioOpvm == opvNorm;
      })
      .toList(growable: false);
});

final psDetalleProvider = FutureProvider.autoDispose
    .family<PsDetalleResponse, String>((ref, idFol) async {
      final api = ref.watch(psApiProvider);
      return api.fetchDetalle(idFol.trim());
    });

final psAdeudosProvider = FutureProvider.autoDispose
    .family<PsAdeudosResponse, PsAdeudosQuery>((ref, query) async {
      final api = ref.watch(psApiProvider);
      return api.fetchAdeudosCliente(query.client, folio: query.folio);
    });

final psPagoSummaryProvider = FutureProvider.autoDispose
    .family<PsPagoSummary, String>((ref, idFol) async {
      final api = ref.watch(psApiProvider);
      return api.fetchSummary(idFol.trim());
    });

final psFormasPagoProvider = FutureProvider.autoDispose
    .family<List<PsFormaPagoItem>, String>((ref, idFol) async {
      final summary = await ref.watch(psPagoSummaryProvider(idFol).future);
      return summary.formas;
    });

final psFormasCatalogProvider =
    FutureProvider.autoDispose<List<PsFormaCatalogItem>>((ref) async {
      final api = ref.watch(psApiProvider);
      return api.fetchFormasPagoCatalog();
    });

class PsPagoDraftFormasNotifier
    extends StateNotifier<List<PsFormaPagoDraftItem>> {
  PsPagoDraftFormasNotifier() : super(const []);

  void add(PsFormaPagoDraftItem item) {
    state = [...state, item];
  }

  void removeByLocalId(String localId) {
    state = state
        .where((item) => item.localId != localId)
        .toList(growable: false);
  }

  void clear() {
    state = const [];
  }
}

final psPagoDraftFormasProvider =
    StateNotifierProvider.family<
      PsPagoDraftFormasNotifier,
      List<PsFormaPagoDraftItem>,
      String
    >((ref, idFol) {
      return PsPagoDraftFormasNotifier();
    });

final psSelectedArtProvider = StateProvider<String?>((ref) => null);

String _normalizeOpvValue(String? value) => (value ?? '').trim().toUpperCase();

final psCrudProvider = effectiveFrontCrudPermissionProvider(
  const EffectiveFrontCrudQuery(frontCode: 'PV_CAJAS', backendCode: 'pagos-servicios'),
);
