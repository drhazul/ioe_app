import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/api_error.dart';

import '../../clientes/clientes_models.dart';
import '../../clientes/clientes_providers.dart';
import '../new_ord/new_ord_dialog.dart';
import '../new_ord/new_ord_models.dart';
import '../new_ord/new_ord_providers.dart';
import '../cotizaciones_date.dart';
import '../cotizaciones_models.dart';
import '../cotizaciones_providers.dart';
import '../pago/pago_cotizacion_providers.dart';
import 'cotizacion_local_state.dart';
import 'datart_models.dart';
import 'datart_providers.dart';
import 'jrq_models.dart';
import 'jrq_providers.dart';
import 'ord_delivery_time.dart';
import 'pvticketlog_models.dart';
import 'pvticketlog_providers.dart';

class DetalleCotPage extends ConsumerStatefulWidget {
  const DetalleCotPage({super.key, required this.idfol});

  final String idfol;

  @override
  ConsumerState<DetalleCotPage> createState() => _DetalleCotPageState();
}

class _DetalleCotPageState extends ConsumerState<DetalleCotPage> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _quickUpcCtrl = TextEditingController();
  final _quickUpcFocus = FocusNode();
  final _sphCtrl = TextEditingController();
  final _cylCtrl = TextEditingController();
  final _adicCtrl = TextEditingController();
  String _searchBy = 'DES';
  String _appliedSearchBy = 'DES';
  String _searchTerm = '';
  double? _selectedDepa;
  double? _selectedSubd;
  double? _selectedClas;
  double? _selectedScla;
  double? _selectedScla2;
  double? _appliedDepa;
  double? _appliedSubd;
  double? _appliedClas;
  double? _appliedScla;
  double? _appliedScla2;
  double? _appliedSph;
  double? _appliedCyl;
  double? _appliedAdic;
  bool _didMergeRemote = false;
  bool _syncingPending = false;
  bool _openingCierre = false;
  bool _addingByQuickUpc = false;
  bool _didRequestInitialQuickUpcFocus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _requestQuickUpcFocus(),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _quickUpcCtrl.dispose();
    _quickUpcFocus.dispose();
    _sphCtrl.dispose();
    _cylCtrl.dispose();
    _adicCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final permission = ref.watch(cotizacionPuedeActualizarProvider);
    final ticketLogPermission = ref.watch(pvTicketLogCrudProvider);
    final ordPermission = ref.watch(pvCtrOrdsCrudProvider);
    final cotizacionAsync = ref.watch(cotizacionProvider(widget.idfol));
    final localState = ref.watch(cotizacionLocalProvider(widget.idfol));
    ref.listen<AsyncValue<List<PvTicketLogItem>>>(
      pvTicketLogListProvider(widget.idfol),
      (prev, next) {
        next.whenData((items) async {
          if (_didMergeRemote) return;
          final remoteItems = items.map(_toLocalItem).toList();
          await ref
              .read(cotizacionLocalProvider(widget.idfol).notifier)
              .mergeRemote(remoteItems);
          _didMergeRemote = true;
          if (!mounted) return;
          final canUpdate = await ref
              .read(cotizacionPuedeActualizarProvider.future)
              .catchError((_) => false);
          if (!mounted) return;
          final cot = await ref
              .read(cotizacionProvider(widget.idfol).future)
              .then<PvCtrFolAsvrModel?>((value) => value, onError: (_) => null);
          if (mounted && cotizacionEditable(cot?.esta, canUpdate)) {
            await _syncPendingItems();
          }
        });
      },
    );

    return cotizacionAsync.when(
      data: (cot) => _buildScaffold(
        context,
        cot,
        localState,
        permission.valueOrNull == true,
        ticketLogPermission.valueOrNull?.canDelete == true,
        ordPermission.valueOrNull?.canUpdate == true,
        ordPermission.valueOrNull?.canDelete == true,
      ),
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Error: $e'))),
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    PvCtrFolAsvrModel cot,
    CotizacionLocalState localState,
    bool canUpdate,
    bool canDeleteTicketLog,
    bool canUpdateOrd,
    bool canDeleteOrd,
  ) {
    final quoteStateEditable = const {
      'PENDIENTE',
      'EDITANDO',
    }.contains(cot.esta?.trim().toUpperCase());
    final isReadOnly = !quoteStateEditable || !canUpdate;
    if (!isReadOnly && !_didRequestInitialQuickUpcFocus) {
      _didRequestInitialQuickUpcFocus = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _requestQuickUpcFocus(),
      );
    }
    final clientesAsync = ref.watch(clientesListProvider);
    final razonSocial = cot.clien == null
        ? '-'
        : clientesAsync.when(
            data: (clientes) {
              final idc = cot.clien!.toDouble();
              final cliente = clientes.firstWhere(
                (c) => c.idc == idc,
                orElse: () => const FactClientShpModel(
                  idc: 0,
                  razonSocialReceptor: '-',
                  rfcReceptor: '-',
                  emailReceptor: '-',
                  rfcEmisor: '-',
                  usoCfdi: '-',
                  codigoPostalReceptor: '-',
                  regimenFiscalReceptor: 0,
                ),
              );
              return cliente.razonSocialReceptor.isEmpty
                  ? '-'
                  : cliente.razonSocialReceptor;
            },
            loading: () => 'Cargando...',
            error: (_, _) => '-',
          );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF3B3B3B),
        foregroundColor: Colors.white,
        titleSpacing: 12,
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _InfoBarInline(
            cotizacion: cot,
            razonSocialReceptor: razonSocial,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Pago y cierre',
            onPressed: isReadOnly || _openingCierre
                ? null
                : () => _openPagoYCierre(cot),
            icon: const Icon(Icons.point_of_sale_outlined),
          ),
        ],
      ),
      body: _buildBody(
        context,
        cot,
        localState,
        razonSocial,
        isReadOnly: isReadOnly,
        canDeleteTicketLog: canDeleteTicketLog && quoteStateEditable,
        canUpdateOrd: canUpdateOrd && quoteStateEditable,
        canDeleteOrd: canDeleteOrd && quoteStateEditable,
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    PvCtrFolAsvrModel cot,
    CotizacionLocalState localState,
    String razonSocial, {
    required bool isReadOnly,
    required bool canDeleteTicketLog,
    required bool canUpdateOrd,
    required bool canDeleteOrd,
  }) {
    final datArtQuery = DatArtQuery(
      suc: cot.suc ?? '',
      by: _appliedSearchBy,
      term: _searchTerm,
      depa: _appliedDepa,
      subd: _appliedSubd,
      clas: _appliedClas,
      scla: _appliedScla,
      scla2: _appliedScla2,
      sph: _appliedSph,
      cyl: _appliedCyl,
      adic: _appliedAdic,
    );
    final hasSearchCriteria =
        _searchTerm.trim().isNotEmpty ||
        _appliedDepa != null ||
        _appliedSubd != null ||
        _appliedClas != null ||
        _appliedScla != null ||
        _appliedScla2 != null ||
        _appliedSph != null ||
        _appliedCyl != null ||
        _appliedAdic != null;
    final datArtAsync = ref.watch(datArtListProvider(datArtQuery));
    final depaAsync = ref.watch(jrqDepaListProvider('PV_CAJAS'));
    final subdAsync = ref.watch(
      jrqSubdListProvider(('PV_CAJAS', _selectedDepa)),
    );
    final clasAsync = ref.watch(
      jrqClasListProvider(('PV_CAJAS', _selectedSubd)),
    );
    final sclaAsync = ref.watch(
      jrqSclaListProvider(('PV_CAJAS', _selectedClas)),
    );
    final scla2Async = ref.watch(
      jrqScla2ListProvider(('PV_CAJAS', _selectedScla)),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 1100;
        final rightPanelListHeight = isWide
            ? (constraints.maxHeight - 240).clamp(260.0, 2000.0).toDouble()
            : 240.0;
        final leftPanelListHeight = isWide
            ? (constraints.maxHeight - 330).clamp(220.0, 2000.0).toDouble()
            : 240.0;
        final leftPanel = _LeftPanel(
          localState: localState,
          readOnly: isReadOnly,
          canDelete: canDeleteTicketLog,
          canUpdateOrd: canUpdateOrd,
          canDeleteOrd: canDeleteOrd,
          listHeight: leftPanelListHeight,
          quickCapture: _QuickUpcPanel(
            controller: _quickUpcCtrl,
            focusNode: _quickUpcFocus,
            enabled: !isReadOnly,
            loading: _addingByQuickUpc,
            onSubmit: () => _addByQuickUpc(cot.suc ?? ''),
          ),
          onRemove: _removeLocalItem,
          onEditQty: _editQuantity,
          onEditPrice: _editPrice,
          onCreateOrd: (item) => _createOrdFromRow(item, cot, razonSocial),
        );
        final rightPanel = _RightPanel(
          datArtAsync: datArtAsync,
          hasSearchCriteria: hasSearchCriteria,
          listHeight: rightPanelListHeight,
          readOnly: isReadOnly,
          onAdd: _addFromDatArt,
        );
        final headerSearch = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: _SearchHeaderPanel(
            searchCtrl: _searchCtrl,
            searchFocus: _searchFocus,
            searchBy: _searchBy,
            onSearchByChanged: (value) =>
                setState(() => _searchBy = value ?? 'DES'),
            depaAsync: depaAsync,
            subdAsync: subdAsync,
            clasAsync: clasAsync,
            sclaAsync: sclaAsync,
            scla2Async: scla2Async,
            selectedDepa: _selectedDepa,
            selectedSubd: _selectedSubd,
            selectedClas: _selectedClas,
            selectedScla: _selectedScla,
            selectedScla2: _selectedScla2,
            onDepaChanged: (value) {
              setState(() {
                _selectedDepa = value;
                _selectedSubd = null;
                _selectedClas = null;
                _selectedScla = null;
                _selectedScla2 = null;
              });
            },
            onSubdChanged: (value) {
              setState(() {
                _selectedSubd = value;
                _selectedClas = null;
                _selectedScla = null;
                _selectedScla2 = null;
              });
            },
            onClasChanged: (value) {
              setState(() {
                _selectedClas = value;
                _selectedScla = null;
                _selectedScla2 = null;
              });
            },
            onSclaChanged: (value) {
              setState(() {
                _selectedScla = value;
                _selectedScla2 = null;
              });
            },
            onScla2Changed: (value) => setState(() => _selectedScla2 = value),
            sphCtrl: _sphCtrl,
            cylCtrl: _cylCtrl,
            adicCtrl: _adicCtrl,
            onSearchApply: _applySearch,
            onClearSearch: _clearSearch,
            enabled: !isReadOnly,
          ),
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HeaderSection(trailing: headerSearch),
                        const SizedBox(height: 12),
                        rightPanel,
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: leftPanel),
                ],
              )
            else ...[
              _HeaderSection(trailing: headerSearch),
              const SizedBox(height: 12),
              rightPanel,
              const SizedBox(height: 12),
              leftPanel,
            ],
          ],
        );
      },
    );
  }

  void _applySearch() {
    final sph = _parseNumber(_sphCtrl.text);
    final cyl = _parseNumber(_cylCtrl.text);
    final adic = _parseNumber(_adicCtrl.text);
    final normalizedSearchTerm = _searchBy == 'UPC'
        ? _normalizeUpcSearchTerm(_searchCtrl.text)
        : _searchCtrl.text.trim();
    if (_searchBy == 'UPC' &&
        normalizedSearchTerm.isNotEmpty &&
        normalizedSearchTerm != _searchCtrl.text.trim()) {
      _searchCtrl.text = normalizedSearchTerm;
      _searchCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _searchCtrl.text.length),
      );
    }
    setState(() {
      _searchTerm = normalizedSearchTerm;
      _appliedSearchBy = _searchBy;
      _appliedDepa = _selectedDepa;
      _appliedSubd = _selectedSubd;
      _appliedClas = _selectedClas;
      _appliedScla = _selectedScla;
      _appliedScla2 = _selectedScla2;
      _appliedSph = sph;
      _appliedCyl = cyl;
      _appliedAdic = adic;
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _sphCtrl.clear();
    _cylCtrl.clear();
    _adicCtrl.clear();
    setState(() {
      _searchBy = 'DES';
      _appliedSearchBy = 'DES';
      _searchTerm = '';
      _selectedDepa = null;
      _selectedSubd = null;
      _selectedClas = null;
      _selectedScla = null;
      _selectedScla2 = null;
      _appliedDepa = null;
      _appliedSubd = null;
      _appliedClas = null;
      _appliedScla = null;
      _appliedScla2 = null;
      _appliedSph = null;
      _appliedCyl = null;
      _appliedAdic = null;
    });
  }

  double? _parseNumber(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  String _normalizeUpcSearchTerm(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 12) {
      return trimmed;
    }
    return digits.substring(0, 12);
  }

  String? _extractUpcFirst12(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 12) return null;
    return digits.substring(0, 12);
  }

  String _normalizeCatalogUpc(String? raw) {
    final digits = (raw ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length < 12) return digits;
    return digits.substring(0, 12);
  }

  Future<void> _addByQuickUpc(String suc) async {
    if (_addingByQuickUpc) return;
    final normalizedSuc = suc.trim();
    if (normalizedSuc.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se encontró sucursal para buscar UPC.'),
        ),
      );
      _requestQuickUpcFocus();
      return;
    }

    final upc12 = _extractUpcFirst12(_quickUpcCtrl.text);
    if (upc12 == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Capture un código EAN13 válido (12+ dígitos).'),
        ),
      );
      _requestQuickUpcFocus();
      return;
    }

    setState(() => _addingByQuickUpc = true);
    try {
      final items = await ref
          .read(datArtApiProvider)
          .fetchArticulos(
            suc: normalizedSuc,
            upc: upc12,
            limit: 120,
            view: 'lite',
          );
      DatArtModel? exactMatch;
      for (final item in items) {
        if (_normalizeCatalogUpc(item.upc) == upc12) {
          exactMatch = item;
          break;
        }
      }
      if (exactMatch == null) {
        await _showQuickUpcNotFoundDialog();
        return;
      }
      await _addFromDatArt(exactMatch);
      _quickUpcCtrl.clear();
    } catch (e) {
      if (!mounted) return;
      final msg = apiErrorMessage(
        e,
        fallback: 'No se pudo buscar o agregar por UPC',
      );
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) {
        setState(() => _addingByQuickUpc = false);
        _requestQuickUpcFocus();
      } else {
        _addingByQuickUpc = false;
      }
    }
  }

  Future<void> _showQuickUpcNotFoundDialog() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          content: const Text('El articulo no existe valide su codigo'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Aceptar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removeLocalItem(CotizacionLocalItem item) async {
    if (_isRelatedCounterMovementItem(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El contramovimiento relacionado solo se elimina al eliminar la ORD del artículo relacionado.',
            ),
          ),
        );
      }
      return;
    }
    if (_hasOrdAssigned(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se puede eliminar artículo cuando tiene ORD asignada. Elimina primero la ORD del artículo relacionado.',
            ),
          ),
        );
      }
      return;
    }
    if (item.syncStatus == SyncStatus.synced) {
      final canDelete = await ref
          .read(pvTicketLogCrudProvider.future)
          .then<bool>(
            (permissions) => permissions.canDelete,
            onError: (_) => false,
          );
      if (!canDelete) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sin permiso para quitar líneas del ticket'),
            ),
          );
        }
        return;
      }
      try {
        await ref.read(pvTicketLogApiProvider).remove(item.id);
        ref.invalidate(pvTicketLogListProvider(widget.idfol));
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No se pudo eliminar del ticket log: $e')),
          );
        }
        return;
      }
    }
    ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .removeItem(item.id);
  }

  Future<String> _deleteOrdFromQuoteLine(
    CotizacionLocalItem item, {
    required String iord,
    required String ticketId,
  }) async {
    final canDelete = await ref
        .read(pvCtrOrdsCrudProvider.future)
        .then<bool>(
          (permissions) => permissions.canDelete,
          onError: (_) => false,
        );
    if (!canDelete) throw Exception('Sin permiso para eliminar la ORD');
    final response = await ref
        .read(newOrdApiProvider)
        .deleteFromQuoteLine(
          DeleteOrdFromQuoteLineRequest(
            iord: iord,
            ticketId: ticketId,
            idfol: widget.idfol,
            art: item.art,
          ),
        );
    await _clearOrdFromItem(item);
    await _refreshRemoteTicketLog(replace: true);
    return response.message.trim().isNotEmpty
        ? response.message.trim()
        : 'ORD eliminada correctamente';
  }

  Future<void> _confirmDeleteOrdFromQuoteLine(
    CotizacionLocalItem item, {
    required String iord,
    required String ticketId,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar ORD'),
        content: Text('¿Deseas eliminar la ORD $iord?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sí, eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final message = await _deleteOrdFromQuoteLine(
        item,
        iord: iord,
        ticketId: ticketId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_ordErrorMessage(error))));
    }
  }

  Future<bool> _markPendiente() async {
    try {
      await ref.read(cotizacionesApiProvider).updateCotizacion(widget.idfol, {
        'ESTA': 'PENDIENTE',
      });
      ref.invalidate(cotizacionProvider(widget.idfol));
      ref.invalidate(cotizacionesListProvider);
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo regularizar a PENDIENTE: $e')),
        );
      }
      return false;
    }
  }

  Future<void> _syncItem(CotizacionLocalItem item) async {
    if (item.syncStatus == SyncStatus.synced) return;
    try {
      final api = ref.read(pvTicketLogApiProvider);
      final payload = _toTicketLog(item);
      final saved = await api.create(payload);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .mergeRemote([_toLocalItem(saved)]);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.synced, error: null);
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 409) {
        await ref
            .read(cotizacionLocalProvider(widget.idfol).notifier)
            .setSyncStatus(item.id, SyncStatus.synced, error: null);
        return;
      }
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.error, error: e.toString());
    }
  }

  Future<void> _editQuantity(CotizacionLocalItem item) async {
    if (_isRelatedCounterMovementItem(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El contramovimiento relacionado solo se elimina al eliminar la ORD del artículo relacionado.',
            ),
          ),
        );
      }
      return;
    }
    if (_hasOrdAssigned(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se permite modificar CTD cuando el artículo ya tiene ORD asignada.',
            ),
          ),
        );
      }
      return;
    }

    final nextQty = await _showQuantityDialog(item.ctd);
    if (nextQty == null) return;
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .updateItem(item.id, ctd: nextQty);
    final updated = ref
        .read(cotizacionLocalProvider(widget.idfol))
        .items
        .firstWhere((e) => e.id == item.id, orElse: () => item);
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .setSyncStatus(item.id, SyncStatus.pending, error: null);
    try {
      await _upsertTicketLog(updated);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.synced, error: null);
    } catch (e) {
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.error, error: e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar cantidad: $e')),
        );
      }
    }
  }

  Future<void> _editPrice(CotizacionLocalItem item) async {
    if (_isRelatedCounterMovementItem(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El contramovimiento relacionado solo se elimina al eliminar la ORD del artículo relacionado.',
            ),
          ),
        );
      }
      return;
    }
    if (_hasOrdAssigned(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se permite modificar PVTA cuando el artículo ya tiene ORD asignada.',
            ),
          ),
        );
      }
      return;
    }

    var targetItem = item;
    if (targetItem.syncStatus != SyncStatus.synced) {
      await _syncItem(targetItem);
      targetItem = ref
          .read(cotizacionLocalProvider(widget.idfol))
          .items
          .firstWhere((e) => e.id == item.id, orElse: () => targetItem);
      if (targetItem.syncStatus != SyncStatus.synced) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se puede editar precio hasta sincronizar el renglón.',
              ),
            ),
          );
        }
        return;
      }
    }

    final nextPrice = await _showPriceDialog(targetItem.pvta);
    if (nextPrice == null) return;

    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .setSyncStatus(item.id, SyncStatus.pending, error: null);

    try {
      final updated = await _updatePriceWithResolvedAuthorization(
        itemId: item.id,
        nextPrice: nextPrice,
      );
      if (updated == null) {
        await ref
            .read(cotizacionLocalProvider(widget.idfol).notifier)
            .setSyncStatus(item.id, SyncStatus.synced, error: null);
        return;
      }
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .mergeRemote([_toLocalItem(updated)]);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.synced, error: null);
      ref.invalidate(pvTicketLogListProvider(widget.idfol));
    } catch (e) {
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.error, error: e.toString());
      if (mounted) {
        final msg = apiErrorMessage(
          e,
          fallback: 'No se pudo actualizar precio',
        );
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<PvTicketLogItem?> _updatePriceWithResolvedAuthorization({
    required String itemId,
    required double nextPrice,
  }) async {
    final api = ref.read(pvTicketLogApiProvider);
    try {
      return await api.updatePrice(itemId, pvta: nextPrice);
    } on DioException catch (e) {
      if (e.response?.statusCode != 403) rethrow;
    }

    final authPassword = await _showSuperPvAuthDialog();
    if (authPassword == null) return null;

    return api.updatePrice(itemId, pvta: nextPrice, authPassword: authPassword);
  }

  Future<void> _createOrdFromRow(
    CotizacionLocalItem item,
    PvCtrFolAsvrModel cot,
    String razonSocial,
  ) async {
    if (_isRelatedCounterMovementItem(item)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El contramovimiento relacionado solo se elimina al eliminar la ORD del artículo relacionado.',
            ),
          ),
        );
      }
      return;
    }
    var targetItem = item;
    if (targetItem.syncStatus != SyncStatus.synced) {
      await _syncItem(targetItem);
      targetItem = ref
          .read(cotizacionLocalProvider(widget.idfol))
          .items
          .firstWhere((e) => e.id == item.id, orElse: () => targetItem);
      if (targetItem.syncStatus != SyncStatus.synced) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se puede crear ORD hasta sincronizar el renglón seleccionado.',
              ),
            ),
          );
        }
        return;
      }
    }

    final ticketId = targetItem.id.trim();
    if (ticketId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se encontró el ID del renglón seleccionado'),
          ),
        );
      }
      return;
    }

    final ordExistente = (targetItem.ord ?? '').trim();
    var canUpdateOrd = false;
    var canDeleteOrd = false;
    try {
      final permissions = await ref.read(pvCtrOrdsCrudProvider.future);
      canUpdateOrd = permissions.canUpdate;
      canDeleteOrd = permissions.canDelete;
    } catch (_) {}
    if (!canUpdateOrd) {
      if (ordExistente.isNotEmpty && canDeleteOrd) {
        await _confirmDeleteOrdFromQuoteLine(
          targetItem,
          iord: ordExistente,
          ticketId: ticketId,
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sin permiso para crear o actualizar ORD'),
          ),
        );
      }
      return;
    }

    final art = (targetItem.art ?? '').trim();
    if (art.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El artículo seleccionado no es válido para crear ORD',
            ),
          ),
        );
      }
      return;
    }

    if (!_isAllowedOrdQty(targetItem.ctd)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'La cantidad registrada para el articulo no permite crear ORD',
            ),
          ),
        );
      }
      return;
    }

    final clien = cot.clien ?? 0;
    Map<String, dynamic>? existingHeader;
    if (ordExistente.isNotEmpty) {
      try {
        existingHeader = await ref
            .read(newOrdApiProvider)
            .fetchOrd(ordExistente);
      } catch (_) {
        existingHeader = null;
      }
    }

    final initialTipo = _extractOrdTipo(existingHeader) ?? kOrdTipoTallado;
    final initialFechaEntrega = _extractDateField(existingHeader, 'FCNM');
    final initialHrEnt = ordDeliveryTime(existingHeader?['HR_ENT']);
    final initialComad = _extractStringField(existingHeader, 'COMAD');
    final initialDescArt =
        _extractStringField(existingHeader, 'DESCART') ?? targetItem.des ?? '';

    if (!mounted) return;

    final dialogResult = await showNewOrdDialog(
      context,
      payload: NewOrdDialogPayload(
        idfol: widget.idfol,
        art: art,
        descArt: initialDescArt,
        ctd: targetItem.ctd,
        clien: clien,
        ncliente: razonSocial,
        estado: cot.esta ?? '',
        suc: cot.suc ?? '',
        opv: cot.opv ?? '',
        ordExistente: ordExistente.isEmpty ? null : ordExistente,
        tipoInicial: initialTipo,
        fechaEntregaInicial: initialFechaEntrega,
        hrEntInicial: initialHrEnt,
        comadInicial: initialComad,
      ),
      canDeleteOrd: canDeleteOrd,
      onAuthorizeRelation: (passwordSupervisor) async {
        try {
          return await ref
              .read(newOrdApiProvider)
              .authorizeRelationTicket(
                passwordSupervisor: passwordSupervisor,
                idfol: widget.idfol,
                ticketId: ticketId,
                art: art,
                ctd: targetItem.ctd,
              );
        } catch (e) {
          throw Exception(
            apiErrorMessage(e, fallback: 'Autorización SUPERPV inválida'),
          );
        }
      },
      onDelete: (dialogResult) async {
        if (ordExistente.isEmpty) {
          throw Exception('No existe una ORD para eliminar en este renglón');
        }
        try {
          return await _deleteOrdFromQuoteLine(
            targetItem,
            iord: ordExistente,
            ticketId: ticketId,
          );
        } catch (error) {
          throw Exception(_ordErrorMessage(error));
        }
      },
      onSubmit: (dialogResult) async {
        try {
          final request = CreateOrdFromQuoteLineRequest(
            idfol: widget.idfol,
            ticketId: ticketId,
            art: art,
            descArt: dialogResult.descArt,
            ctd: targetItem.ctd,
            clien: clien,
            estado: cot.esta ?? '',
            tipo: dialogResult.tipo,
            suc: cot.suc ?? '',
            opv: cot.opv ?? '',
            fechaEntrega: dialogResult.fechaEntrega,
            hrEnt: dialogResult.hrEnt,
            comad: dialogResult.comad,
            ordExistente: ordExistente.isEmpty ? null : ordExistente,
            ticketRel: dialogResult.ticketRel,
            relationAuthorizationToken: dialogResult.relationAuthorizationToken,
          );

          final response = await ref
              .read(newOrdApiProvider)
              .createFromQuoteLine(request);
          final iord = (response.iord ?? '').trim();
          if (iord.isNotEmpty) {
            await _applyOrdToItem(
              targetItem,
              iord,
              ticketRel: dialogResult.ticketRel,
            );
          }
          if ((dialogResult.ticketRel ?? '').trim().isNotEmpty) {
            await _refreshRemoteTicketLog(replace: true);
          }

          return response.message.trim().isNotEmpty
              ? response.message.trim()
              : (response.created
                    ? 'ORD creada correctamente'
                    : 'El artículo ya tiene una ORD');
        } catch (error) {
          throw Exception(_ordErrorMessage(error));
        }
      },
    );
    if (dialogResult == null) return;
    final message = (dialogResult.successMessage ?? '').trim();
    if (message.isEmpty || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _applyOrdToItem(
    CotizacionLocalItem item,
    String iord, {
    String? ticketRel,
  }) async {
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .updateOrd(item.id, iord, ticketRel: ticketRel);
    final updated = ref
        .read(cotizacionLocalProvider(widget.idfol))
        .items
        .firstWhere(
          (e) => e.id == item.id,
          orElse: () => item.copyWith(ord: iord, ticketRel: ticketRel),
        );
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .setSyncStatus(item.id, SyncStatus.pending, error: null);
    try {
      await _upsertTicketLog(updated);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.synced, error: null);
    } catch (error) {
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.error, error: error.toString());
      rethrow;
    }
  }

  Future<void> _clearOrdFromItem(CotizacionLocalItem item) async {
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .updateOrd(item.id, null, ticketRel: '');
    final updated = ref
        .read(cotizacionLocalProvider(widget.idfol))
        .items
        .firstWhere(
          (e) => e.id == item.id,
          orElse: () => item.copyWith(ord: null, ticketRel: null),
        );
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .setSyncStatus(item.id, SyncStatus.pending, error: null);
    try {
      await _upsertTicketLog(updated);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.synced, error: null);
    } catch (error) {
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .setSyncStatus(item.id, SyncStatus.error, error: error.toString());
      rethrow;
    }
    await _refreshRemoteTicketLog(replace: true);
  }

  bool _isAllowedOrdQty(double qty) {
    final epsilon = 0.0001;
    return (qty - 1).abs() < epsilon || (qty - 0.5).abs() < epsilon;
  }

  bool _hasOrdAssigned(CotizacionLocalItem item) {
    return hasOrdAssignedToItem(item);
  }

  bool _isRelatedCounterMovementItem(CotizacionLocalItem item) {
    return isRelatedCounterMovementItem(item);
  }

  String _ordErrorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final code = data['code']?.toString().trim();
        if (code == 'CLIENT_REQUIRED') {
          return 'No se permite crear ORD para cliente seleccionado.';
        }
        if (code == 'INVALID_STATUS') {
          return 'Documento no está en estado PENDIENTE.';
        }
        if (code == 'INVALID_QTY') {
          return 'Cantidad registrada para articulo no permite crear ORD';
        }
        if (code == 'FCNM_REQUIRED') {
          return 'Fecha de entrega es obligatoria.';
        }
        if (code == 'COMAD_REQUIRED') {
          return 'Campo COMAD es obligatorio.';
        }
        if (code == 'ORD_EXISTS') {
          return 'El artículo ya tiene una ORD';
        }
        if (code == 'ORD_NOT_FOUND') {
          return 'La ORD seleccionada no existe.';
        }
        if (code == 'TICKET_LINE_NOT_FOUND') {
          return 'No se encontró renglón seleccionado en ticket.';
        }
        if (code == 'RELATION_AUTH_REQUIRED') {
          return 'Se requiere autorización supervisor para registrar TICKET_REL.';
        }
        if (code == 'RELATION_TICKET_REQUIRED') {
          return 'Debe capturar TICKET_REL para crear ORD relacionada.';
        }
        if (code == 'RELATED_TICKET_MISMATCH') {
          return 'El Articulo o catidad no coresponden en la cotizacion relacionada';
        }
        if (code == 'RELATED_TICKET_CLIENT_MISMATCH') {
          return 'La cotizacion relacionada no corresponde al mismo cliente.';
        }
        if (code == 'RELATION_CREATE_ONLY') {
          return 'La relacion de venta anterior solo aplica al crear una nueva ORD.';
        }
      }
    }
    return apiErrorMessage(error, fallback: 'No se pudo crear la ORD');
  }

  Future<void> _upsertTicketLog(CotizacionLocalItem item) async {
    final api = ref.read(pvTicketLogApiProvider);
    final nextPvtat = item.pvta == null ? item.pvtat : item.ctd * item.pvta!;
    final normalizedOrd = (item.ord ?? '').trim();
    final payload = <String, dynamic>{
      'CTD': item.ctd,
      'PVTAT': nextPvtat,
      'ORD': normalizedOrd.isEmpty ? null : normalizedOrd,
      'TICKET_REL': (item.ticketRel ?? '').trim().isEmpty
          ? null
          : item.ticketRel,
    };
    try {
      final saved = await api.update(item.id, payload);
      await ref
          .read(cotizacionLocalProvider(widget.idfol).notifier)
          .mergeRemote([_toLocalItem(saved)]);
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        final saved = await api.create(_toTicketLog(item));
        await ref
            .read(cotizacionLocalProvider(widget.idfol).notifier)
            .mergeRemote([_toLocalItem(saved)]);
        return;
      }
      if (e is DioException && e.response?.statusCode == 409) {
        return;
      }
      rethrow;
    }
  }

  Future<void> _refreshRemoteTicketLog({bool replace = false}) async {
    final remoteItems = await ref
        .read(pvTicketLogApiProvider)
        .fetchByIdfol(widget.idfol);
    final localItems = remoteItems.map(_toLocalItem).toList();
    final notifier = ref.read(cotizacionLocalProvider(widget.idfol).notifier);
    if (replace) {
      await notifier.replaceWithRemote(localItems);
      return;
    }
    await notifier.mergeRemote(localItems);
  }

  String? _extractStringField(Map<String, dynamic>? row, String key) {
    if (row == null) return null;
    final raw = row[key];
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return text;
  }

  DateTime? _extractDateField(Map<String, dynamic>? row, String key) {
    final raw = _extractStringField(row, key);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  String? _extractOrdTipo(Map<String, dynamic>? row) {
    final tipo = _extractStringField(row, 'TIPO')?.toUpperCase();
    if (tipo == null) return null;
    if (!kOrdTipos.contains(tipo)) return null;
    return tipo;
  }

  Future<double?> _showQuantityDialog(double current) async {
    final ctrl = TextEditingController(text: _formatQty(current));
    String? error;
    StateSetter? dialogSetState;
    return showDialog<double>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Editar cantidad'),
          content: StatefulBuilder(
            builder: (context, setState) {
              dialogSetState = setState;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: ctrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Ej. 1 o 1.5',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('Solo enteros o incrementos de 0.5'),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final raw = ctrl.text.trim().replaceAll(',', '.');
                final value = double.tryParse(raw);
                if (value == null || value <= 0) {
                  error = 'Cantidad inválida';
                  dialogSetState?.call(() {});
                  return;
                }
                final doubleTimes2 = value * 2;
                final isHalfStep =
                    (doubleTimes2 - doubleTimes2.round()).abs() < 0.0001;
                if (!isHalfStep) {
                  error = 'Solo enteros o .5';
                  dialogSetState?.call(() {});
                  return;
                }
                Navigator.of(context).pop(value);
              },
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );
  }

  String _formatQty(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  Future<bool> _syncPendingItems() async {
    while (_syncingPending) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    _syncingPending = true;
    try {
      final items = ref.read(cotizacionLocalProvider(widget.idfol)).items;
      for (final item in items) {
        if (item.syncStatus != SyncStatus.synced) {
          await _syncItem(item);
        }
      }
    } finally {
      _syncingPending = false;
    }
    final hasUnsynced = ref
        .read(cotizacionLocalProvider(widget.idfol))
        .items
        .any((item) => item.syncStatus != SyncStatus.synced);
    return !hasUnsynced;
  }

  Future<String?> _showSuperPvAuthDialog() async {
    final passwordCtrl = TextEditingController();
    String? error;
    bool validating = false;
    bool dialogClosed = false;
    StateSetter? dialogSetState;

    Future<void> validateAndClose(BuildContext dialogContext) async {
      if (validating) return;
      final value = passwordCtrl.text.trim();
      if (value.isEmpty) {
        error = 'Ingresa la contraseña';
        dialogSetState?.call(() {});
        return;
      }

      validating = true;
      error = null;
      dialogSetState?.call(() {});
      try {
        await ref.read(pvTicketLogApiProvider).authorizePrice(value);
        if (!dialogContext.mounted) return;
        if (!mounted) return;
        dialogClosed = true;
        Navigator.of(dialogContext).pop(value);
      } catch (e) {
        error = apiErrorMessage(e, fallback: 'Autorización SUPERPV inválida');
        dialogSetState?.call(() {});
      } finally {
        validating = false;
        if (!dialogClosed) {
          dialogSetState?.call(() {});
        }
      }
    }

    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Autorización SUPERPV'),
          content: StatefulBuilder(
            builder: (context, setState) {
              dialogSetState = setState;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: passwordCtrl,
                    autofocus: true,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Contraseña SUPERPV',
                      errorText: error,
                    ),
                    onSubmitted: (_) async {
                      await validateAndClose(context);
                    },
                  ),
                  if (validating) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(minHeight: 2),
                  ],
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: validating ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: validating ? null : () => validateAndClose(context),
              child: const Text('Autorizar'),
            ),
          ],
        );
      },
    );
  }

  Future<double?> _showPriceDialog(double? current) async {
    final initial = current == null ? '' : current.toStringAsFixed(2);
    final ctrl = TextEditingController(text: initial);
    String? error;
    StateSetter? dialogSetState;
    return showDialog<double>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Editar precio de venta'),
          content: StatefulBuilder(
            builder: (context, setState) {
              dialogSetState = setState;
              return TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  hintText: 'Ej. 199.99',
                  errorText: error,
                ),
                onSubmitted: (_) {
                  final parsed = _parsePriceValue(ctrl.text);
                  if (parsed == null) {
                    error = 'Precio inválido';
                    dialogSetState?.call(() {});
                    return;
                  }
                  Navigator.of(context).pop(parsed);
                },
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final parsed = _parsePriceValue(ctrl.text);
                if (parsed == null) {
                  error = 'Precio inválido';
                  dialogSetState?.call(() {});
                  return;
                }
                Navigator.of(context).pop(parsed);
              },
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );
  }

  double? _parsePriceValue(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed <= 0) return null;
    return (parsed * 100).roundToDouble() / 100;
  }

  Future<void> _openPagoYCierre(PvCtrFolAsvrModel cot) async {
    if (_openingCierre) return;
    setState(() => _openingCierre = true);
    try {
      final selectedTipo = await _showTipoCierreDialog(context);
      if (selectedTipo == null || !mounted) return;

      if (selectedTipo == 'PENDIENTE') {
        final synced = await _syncPendingItems();
        if (!mounted) return;
        if (!synced) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Hay renglones sin sincronizar. Verifica conexión e intenta de nuevo.',
              ),
            ),
          );
          return;
        }

        final pendingSaved = await _markPendiente();
        if (!mounted || !pendingSaved) return;

        ref.invalidate(pvTicketLogListProvider(widget.idfol));
        ref.invalidate(cotizacionesListProvider);
        context.go('/punto-venta/cotizaciones');
        return;
      }

      final synced = await _syncPendingItems();
      if (!mounted) return;
      if (!synced) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Hay renglones sin sincronizar. Verifica conexión e intenta de nuevo.',
            ),
          ),
        );
        return;
      }

      final cierreContext = await ref
          .read(pagoCotizacionApiProvider)
          .fetchContext(widget.idfol);
      if (!mounted) return;

      final rqfacDefault = selectedTipo == 'CA'
          ? false
          : cierreContext.rqfacDefault;
      final uri = Uri(
        path:
            '/punto-venta/cotizaciones/${Uri.encodeComponent(widget.idfol)}/pago',
        queryParameters: {
          'tipotran': selectedTipo,
          'rqfac': rqfacDefault ? '1' : '0',
        },
      );
      await context.push(uri.toString());
      if (!mounted) return;
      ref.invalidate(cotizacionProvider(widget.idfol));
      ref.invalidate(pvTicketLogListProvider(widget.idfol));
      ref.invalidate(cotizacionesListProvider);
    } catch (e) {
      if (!mounted) return;
      final msg = apiErrorMessage(
        e,
        fallback: 'No se pudo abrir la pantalla de pago',
      );
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) {
        setState(() => _openingCierre = false);
      } else {
        _openingCierre = false;
      }
    }
  }

  Future<String?> _showTipoCierreDialog(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Selecciona tipo de cierre'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.note_alt_outlined),
                title: const Text('CA - Cotizacion Abierta'),
                onTap: () => Navigator.of(ctx).pop('CA'),
              ),
              ListTile(
                leading: const Icon(Icons.sell_outlined),
                title: const Text('VF - Venta Finalizada'),
                onTap: () => Navigator.of(ctx).pop('VF'),
              ),
              ListTile(
                leading: const Icon(Icons.save_as_outlined),
                title: const Text('Guardar como pendiente'),
                onTap: () => Navigator.of(ctx).pop('PENDIENTE'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addFromDatArt(DatArtModel match) async {
    final wasEmpty = ref
        .read(cotizacionLocalProvider(widget.idfol))
        .items
        .isEmpty;
    final pvta = match.pvta;
    final pvtat = (pvta ?? 0) * 1;
    final item = CotizacionLocalItem(
      id: _generateUuid(),
      idfol: widget.idfol,
      upc: match.upc,
      art: match.art,
      des: match.des ?? 'No existe en el catalogo',
      ctd: 1,
      pvta: pvta,
      pvtat: pvtat,
      ord: null,
      updatedAt: DateTime.now(),
      syncStatus: SyncStatus.pending,
    );
    await ref
        .read(cotizacionLocalProvider(widget.idfol).notifier)
        .addItem(item);
    if (wasEmpty) {
      await _markPendiente();
    }
    await _syncItem(item);
    _requestQuickUpcFocus();
  }

  void _requestQuickUpcFocus() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_quickUpcFocus.canRequestFocus) return;
      FocusScope.of(context).requestFocus(_quickUpcFocus);
    });
  }

  String _generateUuid() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String toHex(int value) => value.toRadixString(16).padLeft(2, '0');
    final b = bytes.map(toHex).toList();
    return '${b[0]}${b[1]}${b[2]}${b[3]}-${b[4]}${b[5]}-${b[6]}${b[7]}-${b[8]}${b[9]}-${b[10]}${b[11]}${b[12]}${b[13]}${b[14]}${b[15]}';
  }

  CotizacionLocalItem _toLocalItem(PvTicketLogItem item) {
    final qty = item.ctd ?? 0;
    final price = item.pvta ?? 0;
    return CotizacionLocalItem(
      id: item.id,
      idfol: item.idfol ?? widget.idfol,
      upc: item.upc,
      art: item.art,
      des: item.des,
      ctd: qty,
      pvta: item.pvta,
      pvtat: item.pvtat ?? (qty * price),
      ord: item.ord?.trim().isEmpty ?? true ? null : item.ord!.trim(),
      ticketRel: item.ticketRel?.trim().isEmpty ?? true
          ? null
          : item.ticketRel!.trim(),
      iddev: item.iddev,
      ctdd: item.ctdd,
      ctddf: item.ctddf,
      updatedAt: item.updatedAt ?? DateTime.now(),
      syncStatus: SyncStatus.synced,
      syncError: null,
    );
  }

  PvTicketLogItem _toTicketLog(CotizacionLocalItem item) {
    return PvTicketLogItem(
      id: item.id,
      idfol: item.idfol,
      upc: item.upc,
      art: item.art,
      des: item.des,
      ctd: item.ctd,
      pvta: item.pvta,
      pvtat: item.pvtat,
      ord: item.ord,
      ticketRel: item.ticketRel,
      iddev: item.iddev,
      ctdd: item.ctdd,
      ctddf: item.ctddf,
      updatedAt: item.updatedAt,
    );
  }
}

bool hasOrdAssignedToItem(CotizacionLocalItem item) {
  return (item.ord ?? '').trim().isNotEmpty;
}

bool isRelatedCounterMovementItem(CotizacionLocalItem item) {
  return item.isRelatedCounterMovement;
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final headerColor = const Color(0xFF8FC1D4);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: headerColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [?trailing],
      ),
    );
  }
}

class _InfoBarInline extends StatelessWidget {
  const _InfoBarInline({
    required this.cotizacion,
    required this.razonSocialReceptor,
  });

  final PvCtrFolAsvrModel cotizacion;
  final String razonSocialReceptor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _InfoTile(label: 'Sucursal', value: cotizacion.suc ?? '-'),
        const SizedBox(width: 12),
        _InfoTile(label: 'Cotizacion', value: cotizacion.idfol),
        const SizedBox(width: 12),
        _InfoTile(label: 'Fecha', value: formatCotizacionDate(cotizacion.fcn)),
        const SizedBox(width: 12),
        _InfoTile(label: 'Nombre OPV', value: cotizacion.opv ?? '-'),
        const SizedBox(width: 12),
        _InfoTile(
          label: 'N Cliente',
          value: cotizacion.clien?.toString() ?? '-',
        ),
        const SizedBox(width: 12),
        _InfoTile(label: 'Nombre Cliente', value: razonSocialReceptor),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 90, maxWidth: 220),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
            child: SelectableText(
              value,
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeftPanel extends StatelessWidget {
  const _LeftPanel({
    required this.localState,
    required this.readOnly,
    required this.canDelete,
    required this.canUpdateOrd,
    required this.canDeleteOrd,
    required this.listHeight,
    this.quickCapture,
    required this.onRemove,
    required this.onEditQty,
    required this.onEditPrice,
    required this.onCreateOrd,
  });

  final CotizacionLocalState localState;
  final bool readOnly;
  final bool canDelete;
  final bool canUpdateOrd;
  final bool canDeleteOrd;
  final double listHeight;
  final Widget? quickCapture;
  final Future<void> Function(CotizacionLocalItem item) onRemove;
  final Future<void> Function(CotizacionLocalItem item) onEditQty;
  final Future<void> Function(CotizacionLocalItem item) onEditPrice;
  final Future<void> Function(CotizacionLocalItem item) onCreateOrd;

  @override
  Widget build(BuildContext context) {
    final headerStyle = Theme.of(context).textTheme.titleSmall;
    final sortedItems = [...localState.items]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final hasPendingPromo = sortedItems.any(
      (item) => item.syncStatus == SyncStatus.pending,
    );
    final totalText = hasPendingPromo
        ? 'Sincronizando ticket...'
        : _formatMoney(localState.total);
    const rowHeight = 34.0;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (quickCapture != null) ...[
              quickCapture!,
              const SizedBox(height: 12),
            ],
            Text('Total compra', style: headerStyle),
            const SizedBox(height: 8),
            Text('Pzs totales: ${_formatQty(localState.totalPiezas)}'),
            const SizedBox(height: 4),
            Text('Total: $totalText'),
            const SizedBox(height: 12),
            _TableHeader(
              columns: const ['DES', 'CTD', 'PVTA', 'PVTAT', 'ORD'],
              widths: const [220, 60, 80, 90, 130],
            ),
            const Divider(height: 1),
            if (localState.loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (localState.items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sin articulos agregados.'),
              )
            else
              SizedBox(
                height: listHeight,
                child: ListView.separated(
                  itemCount: sortedItems.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, index) {
                    final item = sortedItems[index];
                    final hasOrd = hasOrdAssignedToItem(item);
                    final isCounterMovement = isRelatedCounterMovementItem(
                      item,
                    );
                    final isProtectedRow = hasOrd || isCounterMovement;
                    final isPending = item.syncStatus == SyncStatus.pending;
                    final isError = item.syncStatus == SyncStatus.error;
                    final canRemove = isPending || isError
                        ? !readOnly
                        : canDelete;
                    final pvtaText = isPending
                        ? '...'
                        : item.pvta == null
                        ? '-'
                        : _formatMoney(item.pvta!);
                    final pvtatText = isPending
                        ? '...'
                        : item.pvta == null
                        ? '-'
                        : _formatMoney(item.pvtat);
                    final desText = isPending
                        ? '${item.des ?? '-'} (Sincronizando...)'
                        : isError
                        ? '${item.des ?? '-'} (Error al aplicar promoción)'
                        : (item.des ?? '-');
                    return SizedBox(
                      height: rowHeight,
                      child: _TableRow(
                        children: [
                          _TableCell(
                            width: 220,
                            child: _SelectableDescriptionText(desText),
                          ),
                          _TableCell(
                            width: 60,
                            child: MouseRegion(
                              cursor: readOnly || isProtectedRow
                                  ? SystemMouseCursors.basic
                                  : SystemMouseCursors.click,
                              child: GestureDetector(
                                onDoubleTap: readOnly || isProtectedRow
                                    ? null
                                    : () => onEditQty(item),
                                child: Text(item.ctd.toStringAsFixed(2)),
                              ),
                            ),
                          ),
                          _TableCell(
                            width: 80,
                            child: MouseRegion(
                              cursor: readOnly || isProtectedRow
                                  ? SystemMouseCursors.basic
                                  : SystemMouseCursors.click,
                              child: GestureDetector(
                                onDoubleTap: readOnly || isProtectedRow
                                    ? null
                                    : () => onEditPrice(item),
                                child: Tooltip(
                                  message: isCounterMovement
                                      ? 'Contramovimiento relacionado'
                                      : hasOrd
                                      ? 'No editable: ORD asignada'
                                      : 'Doble clic para editar precio',
                                  child: Text(pvtaText),
                                ),
                              ),
                            ),
                          ),
                          _TableCell(width: 90, child: Text(pvtatText)),
                          _TableCell(
                            width: 130,
                            child: MouseRegion(
                              cursor:
                                  isCounterMovement ||
                                      (!canUpdateOrd &&
                                          !(hasOrd && canDeleteOrd))
                                  ? SystemMouseCursors.basic
                                  : SystemMouseCursors.click,
                              child: GestureDetector(
                                onDoubleTap:
                                    isCounterMovement ||
                                        (!canUpdateOrd &&
                                            !(hasOrd && canDeleteOrd))
                                    ? null
                                    : () => onCreateOrd(item),
                                child: Tooltip(
                                  message: isCounterMovement
                                      ? 'Contramovimiento: se elimina al borrar ORD relacionada'
                                      : 'Doble clic para crear ORD',
                                  child: Text(
                                    item.ord ?? '-',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Quitar',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: isProtectedRow || !canRemove
                                ? null
                                : () => onRemove(item),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _formatMoney(double value) => '\$${value.toStringAsFixed(2)}';

  static String _formatQty(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }
}

class _RightPanel extends StatelessWidget {
  const _RightPanel({
    required this.datArtAsync,
    required this.hasSearchCriteria,
    required this.listHeight,
    required this.readOnly,
    required this.onAdd,
  });

  final AsyncValue<List<DatArtModel>> datArtAsync;
  final bool hasSearchCriteria;
  final double listHeight;
  final bool readOnly;
  final ValueChanged<DatArtModel> onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TableHeader(
              columns: const ['', 'ART', 'UPC', 'DES', 'STOCK', 'PVTA'],
              widths: const [36, 80, 100, 240, 80, 70],
            ),
            const Divider(height: 1),
            SizedBox(
              height: listHeight,
              child: !hasSearchCriteria
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Ingresa un criterio o selecciona filtros para ver articulos.',
                      ),
                    )
                  : datArtAsync.when(
                      data: (items) {
                        if (items.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'Sin articulos para la sucursal seleccionada.',
                            ),
                          );
                        }
                        return ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            const rowHeight = 30.0;
                            final item = items[index];
                            final stock = item.stock?.toStringAsFixed(2) ?? '-';
                            final pvta = item.pvta == null
                                ? '-'
                                : '\$${item.pvta!.toStringAsFixed(2)}';
                            return SizedBox(
                              height: rowHeight,
                              child: _TableRow(
                                children: [
                                  _TableCell(
                                    width: 36,
                                    child: IconButton(
                                      tooltip: 'Agregar',
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        size: 18,
                                      ),
                                      onPressed: readOnly
                                          ? null
                                          : () => onAdd(item),
                                    ),
                                  ),
                                  _TableCell(
                                    width: 80,
                                    child: _SelectableDescriptionText(item.art),
                                  ),
                                  _TableCell(
                                    width: 100,
                                    child: _SelectableDescriptionText(item.upc),
                                  ),
                                  _TableCell(
                                    width: 240,
                                    child: _SelectableDescriptionText(
                                      item.des ?? '-',
                                    ),
                                  ),
                                  _TableCell(
                                    width: 80,
                                    child: _SelectableDescriptionText(stock),
                                  ),
                                  _TableCell(
                                    width: 70,
                                    child: _SelectableDescriptionText(pvta),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('Error al cargar DAT_ART: $e'),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _QuickUpcPanel extends StatelessWidget {
  const _QuickUpcPanel({
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.enabled,
    required this.loading,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;
  final bool enabled;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Digite o Escanea',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled && !loading,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 8,
              ),
              hintText: 'EAN13 (Enter para agregar)',
              suffixIcon: loading
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SearchHeaderPanel extends StatelessWidget {
  const _SearchHeaderPanel({
    required this.searchCtrl,
    required this.searchFocus,
    required this.searchBy,
    required this.onSearchByChanged,
    required this.depaAsync,
    required this.subdAsync,
    required this.clasAsync,
    required this.sclaAsync,
    required this.scla2Async,
    required this.selectedDepa,
    required this.selectedSubd,
    required this.selectedClas,
    required this.selectedScla,
    required this.selectedScla2,
    required this.onDepaChanged,
    required this.onSubdChanged,
    required this.onClasChanged,
    required this.onSclaChanged,
    required this.onScla2Changed,
    required this.sphCtrl,
    required this.cylCtrl,
    required this.adicCtrl,
    required this.onSearchApply,
    required this.onClearSearch,
    required this.enabled,
  });

  final TextEditingController searchCtrl;
  final FocusNode searchFocus;
  final String searchBy;
  final ValueChanged<String?> onSearchByChanged;
  final AsyncValue<List<JrqDepaModel>> depaAsync;
  final AsyncValue<List<JrqSubdModel>> subdAsync;
  final AsyncValue<List<JrqClasModel>> clasAsync;
  final AsyncValue<List<JrqSclaModel>> sclaAsync;
  final AsyncValue<List<JrqScla2Model>> scla2Async;
  final double? selectedDepa;
  final double? selectedSubd;
  final double? selectedClas;
  final double? selectedScla;
  final double? selectedScla2;
  final ValueChanged<double?> onDepaChanged;
  final ValueChanged<double?> onSubdChanged;
  final ValueChanged<double?> onClasChanged;
  final ValueChanged<double?> onSclaChanged;
  final ValueChanged<double?> onScla2Changed;
  final TextEditingController sphCtrl;
  final TextEditingController cylCtrl;
  final TextEditingController adicCtrl;
  final VoidCallback onSearchApply;
  final VoidCallback onClearSearch;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return _SearchFilters(
      searchCtrl: searchCtrl,
      searchFocus: searchFocus,
      searchBy: searchBy,
      onSearchByChanged: onSearchByChanged,
      depaAsync: depaAsync,
      subdAsync: subdAsync,
      clasAsync: clasAsync,
      sclaAsync: sclaAsync,
      scla2Async: scla2Async,
      selectedDepa: selectedDepa,
      selectedSubd: selectedSubd,
      selectedClas: selectedClas,
      selectedScla: selectedScla,
      selectedScla2: selectedScla2,
      onDepaChanged: onDepaChanged,
      onSubdChanged: onSubdChanged,
      onClasChanged: onClasChanged,
      onSclaChanged: onSclaChanged,
      onScla2Changed: onScla2Changed,
      sphCtrl: sphCtrl,
      cylCtrl: cylCtrl,
      adicCtrl: adicCtrl,
      onSearchApply: onSearchApply,
      onClearSearch: onClearSearch,
      enabled: enabled,
    );
  }
}

class _SearchFilters extends StatelessWidget {
  const _SearchFilters({
    required this.searchCtrl,
    required this.searchFocus,
    required this.searchBy,
    required this.onSearchByChanged,
    required this.depaAsync,
    required this.subdAsync,
    required this.clasAsync,
    required this.sclaAsync,
    required this.scla2Async,
    required this.selectedDepa,
    required this.selectedSubd,
    required this.selectedClas,
    required this.selectedScla,
    required this.selectedScla2,
    required this.onDepaChanged,
    required this.onSubdChanged,
    required this.onClasChanged,
    required this.onSclaChanged,
    required this.onScla2Changed,
    required this.sphCtrl,
    required this.cylCtrl,
    required this.adicCtrl,
    required this.onSearchApply,
    required this.onClearSearch,
    required this.enabled,
  });

  final TextEditingController searchCtrl;
  final FocusNode searchFocus;
  final String searchBy;
  final ValueChanged<String?> onSearchByChanged;
  final AsyncValue<List<JrqDepaModel>> depaAsync;
  final AsyncValue<List<JrqSubdModel>> subdAsync;
  final AsyncValue<List<JrqClasModel>> clasAsync;
  final AsyncValue<List<JrqSclaModel>> sclaAsync;
  final AsyncValue<List<JrqScla2Model>> scla2Async;
  final double? selectedDepa;
  final double? selectedSubd;
  final double? selectedClas;
  final double? selectedScla;
  final double? selectedScla2;
  final ValueChanged<double?> onDepaChanged;
  final ValueChanged<double?> onSubdChanged;
  final ValueChanged<double?> onClasChanged;
  final ValueChanged<double?> onSclaChanged;
  final ValueChanged<double?> onScla2Changed;
  final TextEditingController sphCtrl;
  final TextEditingController cylCtrl;
  final TextEditingController adicCtrl;
  final VoidCallback onSearchApply;
  final VoidCallback onClearSearch;
  final bool enabled;
  static const double _filterHeight = 28;
  static const double _filterFontSize = 11;
  static const EdgeInsets _filterPadding = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 6,
  );
  static const double _filterMenuWidth = 260;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buscar por:',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  iconSize: 16,
                  style: const TextStyle(fontSize: _filterFontSize),
                  items: const [
                    DropdownMenuItem(
                      value: 'ART',
                      child: Text(
                        'ART',
                        style: TextStyle(fontSize: _filterFontSize),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'UPC',
                      child: Text(
                        'UPC',
                        style: TextStyle(fontSize: _filterFontSize),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'DES',
                      child: Text(
                        'DES',
                        style: TextStyle(fontSize: _filterFontSize),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'MODELO',
                      child: Text(
                        'MODELO',
                        style: TextStyle(fontSize: _filterFontSize),
                      ),
                    ),
                  ],
                  initialValue: searchBy,
                  onChanged: enabled ? onSearchByChanged : null,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: _filterPadding,
                    constraints: BoxConstraints.tightFor(height: _filterHeight),
                  ),
                ),
              ),
              SizedBox(
                width: 140,
                child: TextField(
                  controller: searchCtrl,
                  focusNode: searchFocus,
                  enabled: enabled,
                  onSubmitted: enabled ? (_) => onSearchApply() : null,
                  style: const TextStyle(fontSize: _filterFontSize),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: _filterPadding,
                    constraints: BoxConstraints.tightFor(height: _filterHeight),
                    hintText: 'Coloque Buqueda',
                    hintStyle: TextStyle(fontSize: _filterFontSize),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _JrqDropdown<JrqDepaModel>(
                label: 'DEP',
                width: 80,
                asyncItems: depaAsync,
                value: selectedDepa,
                enabled: enabled,
                itemValue: (item) => item.depa,
                itemLabel: (item) => _formatOption(item.depa, item.ddepa),
                onChanged: onDepaChanged,
              ),
              _JrqDropdown<JrqSubdModel>(
                label: 'SDEP',
                width: 80,
                asyncItems: subdAsync,
                value: selectedSubd,
                enabled: enabled && selectedDepa != null,
                itemValue: (item) => item.subd,
                itemLabel: (item) => _formatOption(item.subd, item.dsubd),
                onChanged: onSubdChanged,
              ),
              _JrqDropdown<JrqClasModel>(
                label: 'CLS',
                width: 80,
                asyncItems: clasAsync,
                value: selectedClas,
                enabled: enabled && selectedSubd != null,
                itemValue: (item) => item.clas,
                itemLabel: (item) => _formatOption(item.clas, item.dclas),
                onChanged: onClasChanged,
              ),
              _JrqDropdown<JrqSclaModel>(
                label: 'SCLS',
                width: 80,
                asyncItems: sclaAsync,
                value: selectedScla,
                enabled: enabled && selectedClas != null,
                itemValue: (item) => item.scla,
                itemLabel: (item) => _formatOption(item.scla, item.dscla),
                onChanged: onSclaChanged,
              ),
              _JrqDropdown<JrqScla2Model>(
                label: 'SCLS2',
                width: 80,
                asyncItems: scla2Async,
                value: selectedScla2,
                enabled: enabled && selectedScla != null,
                itemValue: (item) => item.scla2,
                itemLabel: (item) => _formatOption(item.scla2, item.dscla2),
                onChanged: onScla2Changed,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MiniField(label: 'SPH', controller: sphCtrl, enabled: enabled),
              _MiniField(label: 'CYL', controller: cylCtrl, enabled: enabled),
              _MiniField(label: 'ADIC', controller: adicCtrl, enabled: enabled),
              IconButton(
                tooltip: 'Buscar',
                onPressed: enabled ? onSearchApply : null,
                icon: const Icon(Icons.search, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: _filterHeight,
                  height: _filterHeight,
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Limpiar',
                onPressed: enabled ? onClearSearch : null,
                icon: const Icon(Icons.clear, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: _filterHeight,
                  height: _filterHeight,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatOption(double value, String? description) {
    final id = _formatNumber(value);
    final desc = (description ?? '').trim();
    if (desc.isEmpty) return id;
    return '$id - $desc';
  }

  static String _formatNumber(double value) {
    final intValue = value.toInt();
    if (value == intValue) return intValue.toString();
    return value.toString();
  }
}

class _MiniField extends StatelessWidget {
  const _MiniField({
    required this.label,
    required this.controller,
    required this.enabled,
  });

  final String label;
  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 70,
      child: TextField(
        controller: controller,
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: _SearchFilters._filterPadding,
          labelStyle: const TextStyle(fontSize: _SearchFilters._filterFontSize),
          constraints: const BoxConstraints.tightFor(
            height: _SearchFilters._filterHeight,
          ),
          border: const OutlineInputBorder(),
        ),
        style: const TextStyle(fontSize: _SearchFilters._filterFontSize),
      ),
    );
  }
}

class _JrqDropdown<T> extends StatelessWidget {
  const _JrqDropdown({
    required this.label,
    required this.width,
    required this.asyncItems,
    required this.value,
    required this.enabled,
    required this.itemValue,
    required this.itemLabel,
    required this.onChanged,
  });

  final String label;
  final double width;
  final AsyncValue<List<T>> asyncItems;
  final double? value;
  final bool enabled;
  final double Function(T) itemValue;
  final String Function(T) itemLabel;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final maxMenuWidth = screenWidth - 24;
    final menuWidth = min(
      maxMenuWidth,
      max(width, _SearchFilters._filterMenuWidth),
    );
    return SizedBox(
      width: width,
      child: asyncItems.when(
        data: (items) {
          final menuItems = <DropdownMenuItem<double?>>[
            const DropdownMenuItem<double?>(
              value: null,
              child: Text(
                '',
                style: TextStyle(fontSize: _SearchFilters._filterFontSize),
              ),
            ),
            ...items.map(
              (item) => DropdownMenuItem<double?>(
                value: itemValue(item),
                child: Text(
                  itemLabel(item),
                  overflow: TextOverflow.visible,
                  softWrap: true,
                  style: const TextStyle(
                    fontSize: _SearchFilters._filterFontSize,
                  ),
                ),
              ),
            ),
          ];
          final selectedWidgets = <Widget>[
            const Text(
              '',
              style: TextStyle(fontSize: _SearchFilters._filterFontSize),
            ),
            ...items.map(
              (item) => Text(
                itemLabel(item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: _SearchFilters._filterFontSize,
                ),
              ),
            ),
          ];
          final hasValue =
              value != null && menuItems.any((item) => item.value == value);
          return _buildDropdown(
            context: context,
            menuItems: menuItems,
            selectedItemBuilder: (context) => selectedWidgets,
            value: hasValue ? value : null,
            enabled: enabled,
            menuWidth: menuWidth,
          );
        },
        loading: () => _buildDropdown(
          context: context,
          menuItems: const [
            DropdownMenuItem<double?>(
              value: null,
              child: Text(
                '...',
                style: TextStyle(fontSize: _SearchFilters._filterFontSize),
              ),
            ),
          ],
          value: null,
          enabled: false,
          menuWidth: menuWidth,
        ),
        error: (_, _) => _buildDropdown(
          context: context,
          menuItems: const [
            DropdownMenuItem<double?>(
              value: null,
              child: Text(
                'Err',
                style: TextStyle(fontSize: _SearchFilters._filterFontSize),
              ),
            ),
          ],
          value: null,
          enabled: false,
          menuWidth: menuWidth,
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required BuildContext context,
    required List<DropdownMenuItem<double?>> menuItems,
    DropdownButtonBuilder? selectedItemBuilder,
    required double? value,
    required bool enabled,
    required double menuWidth,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
        contentPadding: _SearchFilters._filterPadding,
        labelStyle: const TextStyle(fontSize: _SearchFilters._filterFontSize),
        constraints: const BoxConstraints.tightFor(
          height: _SearchFilters._filterHeight,
        ),
      ),
      isEmpty: value == null,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<double?>(
          key: ValueKey<double?>(value),
          isExpanded: true,
          iconSize: 16,
          value: value,
          items: menuItems,
          selectedItemBuilder: selectedItemBuilder,
          onChanged: enabled ? onChanged : null,
          style: const TextStyle(fontSize: _SearchFilters._filterFontSize),
          itemHeight: null,
          menuWidth: menuWidth,
          isDense: true,
        ),
      ),
    );
  }
}

class _SelectableDescriptionText extends StatelessWidget {
  const _SelectableDescriptionText(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    final text = value.trim().isEmpty ? '-' : value.trim();
    return Tooltip(
      message: text,
      waitDuration: const Duration(milliseconds: 250),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SelectableText(text, maxLines: 1),
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.columns, required this.widths});

  final List<String> columns;
  final List<double> widths;

  @override
  Widget build(BuildContext context) {
    return _TableRow(
      children: [
        for (var i = 0; i < columns.length; i++)
          _TableCell(
            width: widths[i],
            child: Text(
              columns[i],
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: children),
    );
  }
}

class _TableCell extends StatelessWidget {
  const _TableCell({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: _SearchFilters._filterFontSize),
          child: child,
        ),
      ),
    );
  }
}
