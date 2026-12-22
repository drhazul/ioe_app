import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'pago_cotizacion_api.dart';
import 'pago_cotizacion_models.dart';

const Object _errorUnset = Object();

class PagoCotizacionState {
  const PagoCotizacionState({
    required this.idfol,
    required this.loading,
    required this.submitting,
    required this.initialized,
    required this.tipotran,
    required this.rqfac,
    required this.context,
    required this.totales,
    required this.formas,
    required this.error,
  });

  factory PagoCotizacionState.initial(String idfol) => PagoCotizacionState(
    idfol: idfol,
    loading: false,
    submitting: false,
    initialized: false,
    tipotran: 'VF',
    rqfac: false,
    context: null,
    totales: null,
    formas: const [],
    error: null,
  );

  final String idfol;
  final bool loading;
  final bool submitting;
  final bool initialized;
  final String tipotran;
  final bool rqfac;
  final PagoCierreContext? context;
  final PagoCierreTotales? totales;
  final List<PagoCierreFormaDraft> formas;
  final String? error;

  String get visibleIdfol {
    final current = context?.idfol.trim() ?? '';
    return current.isNotEmpty ? current : idfol;
  }

  double get sumPagos => formas.fold(0.0, (acc, item) => acc + item.impp);

  bool get totalsReady => initialized && !loading && totales != null;

  PagoCotizacionState copyWith({
    bool? loading,
    bool? submitting,
    bool? initialized,
    String? tipotran,
    bool? rqfac,
    PagoCierreContext? context,
    PagoCierreTotales? totales,
    List<PagoCierreFormaDraft>? formas,
    Object? error = _errorUnset,
  }) {
    return PagoCotizacionState(
      idfol: idfol,
      loading: loading ?? this.loading,
      submitting: submitting ?? this.submitting,
      initialized: initialized ?? this.initialized,
      tipotran: tipotran ?? this.tipotran,
      rqfac: rqfac ?? this.rqfac,
      context: context ?? this.context,
      totales: totales ?? this.totales,
      formas: formas ?? this.formas,
      error: identical(error, _errorUnset) ? this.error : error as String?,
    );
  }
}

final pagoCotizacionApiProvider = Provider<PagoCotizacionApi>(
  (ref) => PagoCotizacionApi(ref.read(dioProvider)),
);

final pagoFormasCatalogProvider =
    FutureProvider.autoDispose<List<PagoFormaCatalogItem>>((ref) async {
      final api = ref.read(pagoCotizacionApiProvider);
      return api.fetchFormasPago();
    });

final pagoCotizacionControllerProvider = StateNotifierProvider.autoDispose
    .family<PagoCotizacionController, PagoCotizacionState, String>(
      (ref, idfol) => PagoCotizacionController(
        ref.read(pagoCotizacionApiProvider),
        idfol: idfol,
      ),
    );

class PagoCotizacionController extends StateNotifier<PagoCotizacionState> {
  PagoCotizacionController(this._api, {required String idfol})
    : super(PagoCotizacionState.initial(idfol));

  final PagoCotizacionApi _api;

  Future<void> initialize({
    bool canUpdate = false,
    required String tipotran,
    required bool rqfac,
  }) async {
    final normalizedTipo = _normalizeTipoTran(tipotran);
    state = state.copyWith(
      loading: true,
      tipotran: normalizedTipo,
      rqfac: normalizedTipo == 'CA' ? false : rqfac,
      error: null,
    );

    try {
      final context = await _api.fetchContext(state.idfol);
      if (canUpdate && normalizedTipo == 'CA' && !_isEstadoPagado(context.esta)) {
        await _api.updateRqfac(idfol: state.idfol, rqfac: false);
      }
      final effectiveRqfac = normalizedTipo == 'CA'
          ? false
          : (rqfac || context.rqfacDefault);
      final preview = await _api.preview(
        idfol: state.idfol,
        tipotran: normalizedTipo,
        rqfac: effectiveRqfac,
        suc: context.suc,
      );
      final shouldHydratePersistedForms = _isEstadoPagado(preview.context.esta);
      final persistedForms = shouldHydratePersistedForms
          ? await _loadPersistedForms(preview.context.idfol)
          : const <PagoCierreFormaDraft>[];

      state = state.copyWith(
        loading: false,
        initialized: true,
        context: preview.context,
        tipotran: normalizedTipo,
        rqfac: preview.totales.rqfac,
        totales: preview.totales,
        formas: persistedForms,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        initialized: false,
        error: apiErrorMessage(e, fallback: 'No se pudo inicializar pago'),
      );
    }
  }

  Future<void> setTipoTran(String tipotran) async {
    final normalized = _normalizeTipoTran(tipotran);
    if (normalized == state.tipotran) return;
    if (state.formas.isNotEmpty) {
      state = state.copyWith(
        error:
            'No se puede cambiar el tipo de cierre cuando ya hay formas de pago registradas',
      );
      return;
    }
    final previousTipo = state.tipotran;
    final previousRqfac = state.rqfac;
    final nextRqfac = normalized == 'CA' ? false : state.rqfac;
    state = state.copyWith(tipotran: normalized, rqfac: nextRqfac, error: null);

    if (normalized == 'CA') {
      try {
        await _api.updateRqfac(idfol: state.idfol, rqfac: false);
      } catch (e) {
        state = state.copyWith(
          tipotran: previousTipo,
          rqfac: previousRqfac,
          error: apiErrorMessage(
            e,
            fallback: 'No se pudo actualizar RQFAC para cierre CA',
          ),
        );
        return;
      }
    }

    await _refreshPreview();
  }

  Future<void> setRqfac(bool value) async {
    if (state.tipotran == 'CA') return;
    if (state.formas.isNotEmpty) {
      state = state.copyWith(
        error:
            'No se puede cambiar RQFAC cuando ya hay formas de pago registradas',
      );
      return;
    }
    final previous = state.rqfac;
    state = state.copyWith(rqfac: value, error: null);
    try {
      await _api.updateRqfac(idfol: state.idfol, rqfac: value);
      await _refreshPreview();
    } catch (e) {
      state = state.copyWith(
        loading: false,
        rqfac: previous,
        error: apiErrorMessage(e, fallback: 'No se pudo guardar RQFAC'),
      );
    }
  }

  void addForma({required String form, required double impp, String? aut}) {
    if (!state.totalsReady) {
      state = state.copyWith(error: 'No se pudo validar el total de la cotización');
      return;
    }
    final normalizedForm = form.trim().toUpperCase();
    final creditoError = _validateCreditoDeudorCombination(
      form: normalizedForm,
      existing: state.formas,
    );
    if (creditoError != null) {
      state = state.copyWith(error: creditoError);
      return;
    }
    final total = state.totales?.total ?? 0.0;
    final faltante = _round2(
      total > state.sumPagos ? total - state.sumPagos : 0.0,
    );
    final isEfectivo = normalizedForm == 'EFECTIVO';
    if (total > 0 && (state.sumPagos + 0.0001) >= total) {
      state = state.copyWith(
        error:
            'El importe de la cotización ya está cubierto. No puede agregar más formas de pago',
      );
      return;
    }
    if (!isEfectivo && total > 0 && impp - faltante > 0.0001) {
      state = state.copyWith(
        error:
            'El importe de la forma no puede ser mayor al faltante por pagar (${_money(faltante)})',
      );
      return;
    }

    final next = [
      ...state.formas,
      PagoCierreFormaDraft(
        id: _nextId(),
        form: normalizedForm,
        impp: impp,
        aut: aut?.trim().isEmpty ?? true ? null : aut!.trim(),
      ),
    ];
    state = state.copyWith(formas: next, error: null);
  }

  void updateForma(
    String id, {
    required String form,
    required double impp,
    String? aut,
  }) {
    final normalizedForm = form.trim().toUpperCase();
    final otrasFormas = state.formas.where((item) => item.id != id).toList();
    final creditoError = _validateCreditoDeudorCombination(
      form: normalizedForm,
      existing: otrasFormas,
    );
    if (creditoError != null) {
      state = state.copyWith(error: creditoError);
      return;
    }
    final total = state.totales?.total ?? 0.0;
    final sumOtros = otrasFormas.fold(0.0, (acc, item) => acc + item.impp);
    final faltante = _round2(total > sumOtros ? total - sumOtros : 0.0);
    final isEfectivo = normalizedForm == 'EFECTIVO';
    if (!isEfectivo && total > 0 && impp - faltante > 0.0001) {
      state = state.copyWith(
        error:
            'El importe de la forma no puede ser mayor al faltante por pagar (${_money(faltante)})',
      );
      return;
    }

    final next = state.formas.map((item) {
      if (item.id != id) return item;
      return item.copyWith(
        form: normalizedForm,
        impp: impp,
        aut: aut?.trim().isEmpty ?? true ? null : aut!.trim(),
      );
    }).toList();
    state = state.copyWith(formas: next, error: null);
  }

  void removeForma(String id) {
    final next = state.formas.where((item) => item.id != id).toList();
    state = state.copyWith(formas: next, error: null);
  }

  Future<void> retryMb51() async {
    state = state.copyWith(submitting: true, error: null);
    try {
      await _api.retryMb51(state.idfol);
      final refreshedContext = await _api.fetchContext(state.idfol);
      state = state.copyWith(
        submitting: false,
        context: refreshedContext,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(
        submitting: false,
        error: apiErrorMessage(e, fallback: 'No se pudo reintentar MB51'),
      );
      rethrow;
    }
  }

  Future<PagoCierreResponse> finalizar({String? idopv}) async {
    if (!state.totalsReady || state.submitting || state.context == null) {
      throw Exception('No se pudo cargar el contexto de cierre');
    }
    final total = state.totales!.total;
    if (state.formas.isEmpty && total > 0) {
      throw Exception('Debe agregar al menos una forma de pago');
    }
    final creditoDeudorCount = state.formas
        .where((item) => _isCreditoODeudor(item.form))
        .length;
    if (creditoDeudorCount > 0 && state.formas.length > 1) {
      throw Exception(
        'Las formas CREDITO y DEUDOR no se pueden combinar con otras formas de pago',
      );
    }
    if (creditoDeudorCount > 1) {
      throw Exception(
        'Las formas CREDITO/DEUDOR solo pueden registrarse una vez',
      );
    }

    state = state.copyWith(submitting: true, error: null);
    try {
      final response = await _api.cerrar(
        idfol: state.idfol,
        suc: state.context!.suc,
        tipotran: state.tipotran,
        rqfac: state.rqfac,
        idopv: idopv,
        formas: state.formas,
      );
      PagoCierreContext? refreshedContext;
      try {
        refreshedContext = await _api.fetchContext(response.idfol);
      } catch (_) {
        try {
          refreshedContext = await _api.fetchContext(state.idfol);
        } catch (_) {
          refreshedContext = null;
        }
      }
      state = state.copyWith(
        submitting: false,
        context: refreshedContext ?? state.context,
        totales: response.totales,
        error: null,
      );
      return response;
    } catch (e) {
      state = state.copyWith(
        submitting: false,
        error: apiErrorMessage(e, fallback: 'No se pudo finalizar el cierre'),
      );
      rethrow;
    }
  }

  Future<void> _refreshPreview() async {
    final context = state.context;
    if (context == null) return;

    state = state.copyWith(loading: true, error: null);
    try {
      final preview = await _api.preview(
        idfol: state.idfol,
        tipotran: state.tipotran,
        rqfac: state.rqfac,
        suc: context.suc,
      );
      state = state.copyWith(
        loading: false,
        initialized: true,
        context: preview.context,
        rqfac: preview.totales.rqfac,
        totales: preview.totales,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        initialized: false,
        error: apiErrorMessage(e, fallback: 'No se pudo recalcular totales'),
      );
    }
  }

  Future<List<PagoCierreFormaDraft>> _loadPersistedForms(String idfol) async {
    try {
      final preview = await _api.fetchPrintPreview(idfol);
      return preview.formas
          .map(
            (item) => PagoCierreFormaDraft(
              id: item.idf.trim().isNotEmpty ? item.idf.trim() : _nextId(),
              form: item.form,
              impp: _round2(item.impp),
              aut: item.aut?.trim().isEmpty ?? true ? null : item.aut!.trim(),
            ),
          )
          .toList();
    } catch (_) {
      return const <PagoCierreFormaDraft>[];
    }
  }

  String _normalizeTipoTran(String value) {
    final text = value.trim().toUpperCase();
    return text == 'CA' ? 'CA' : 'VF';
  }

  bool _isEstadoPagado(String? value) {
    final estado = (value ?? '').trim().toUpperCase();
    return estado == 'PAGADO' ||
        estado == 'MB51PROCES' ||
        estado == 'TRANSMITIR';
  }

  String? _validateCreditoDeudorCombination({
    required String form,
    required List<PagoCierreFormaDraft> existing,
  }) {
    final normalized = form.trim().toUpperCase();
    if (_isCreditoODeudor(normalized)) {
      if (existing.isNotEmpty) {
        return 'Las formas CREDITO y DEUDOR no se pueden combinar con otras formas de pago';
      }
      return null;
    }
    final hasCreditoDeudor = existing.any(
      (item) => _isCreditoODeudor(item.form),
    );
    if (hasCreditoDeudor) {
      return 'Las formas CREDITO y DEUDOR no se pueden combinar con otras formas de pago';
    }
    return null;
  }

  String _nextId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    // En Flutter Web, `1 << 32` puede evaluarse a 0; usar literal evita RangeError.
    final random = Random.secure().nextInt(0x100000000).toRadixString(16);
    return '$now-$random';
  }
}

double _round2(double value) =>
    (value.isFinite ? (value * 100).roundToDouble() / 100 : 0.0);

String _money(double value) => '\$${value.toStringAsFixed(2)}';

bool _isCreditoODeudor(String form) {
  final normalized = form.trim().toUpperCase();
  return normalized == 'CREDITO' || normalized == 'DEUDOR';
}
