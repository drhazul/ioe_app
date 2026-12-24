import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/app_theme.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/terminal_name.dart';
import 'package:ioe_app/features/masterdata/access/access_permission_refresh.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/admin_opv_selector.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_providers.dart';
import 'package:uuid/uuid.dart';

import 'cotizacion_creacion_pendiente.dart';
import 'cotizaciones_models.dart';
import 'cotizaciones_providers.dart';
import 'cotizaciones_date.dart';

class CotizacionesPage extends ConsumerStatefulWidget {
  const CotizacionesPage({super.key});

  @override
  ConsumerState<CotizacionesPage> createState() => _CotizacionesPageState();
}

class _CotizacionesPageState extends ConsumerState<CotizacionesPage> {
  final _searchCtrl = TextEditingController();
  final _opvCtrl = TextEditingController();
  final _sucCtrl = TextEditingController();
  PvCtrFolAsvrModel? _selected;
  bool _isAdmin = false;
  bool _canCreate = false;
  bool _canUpdate = false;
  bool _creating = false;
  bool _scopeError = false;
  List<String> _branches = const [];
  String? _userSuc;
  String? _userOpv;
  bool _contextReady = false;
  int _scopeRequest = 0;
  CotizacionesPanelQuery _query = const CotizacionesPanelQuery();

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _opvCtrl.dispose();
    _sucCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    listenForPermissionReload(
      ref,
      cotizacionesCrudProvider,
      _reloadAfterPermissionChange,
    );
    if (_scopeError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cotizaciones')),
        body: Center(
          child: TextButton(
            onPressed: _refreshAccessContext,
            child: const Text('Sin acceso o error de conexión. Reintentar'),
          ),
        ),
      );
    }
    if (!_contextReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final cotizacionesAsync = ref.watch(cotizacionesListProvider);
    final isAdmin = _isAdmin;
    final hasUserSuc = (_userSuc ?? '').trim().isNotEmpty;
    final hasUserOpv = (_userOpv ?? '').trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel de cotizaciones'),
        actions: [
          IconButton(
            onPressed: _refreshAccessContext,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refrescar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _canCreate && !_creating
            ? () => _confirmCreate(context, ref)
            : null,
        child: const Icon(Icons.add),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.canvas, AppColors.canvasAlt],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: cotizacionesAsync.when(
          data: (cotizaciones) => RefreshIndicator(
            onRefresh: () async {
              await _refreshAccessContext();
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _TopFilters(
                  opvCtrl: _opvCtrl,
                  sucCtrl: _sucCtrl,
                  searchCtrl: _searchCtrl,
                  isAdmin: isAdmin,
                  branches: _branches,
                  hasUserOpv: hasUserOpv,
                  hasUserSuc: hasUserSuc,
                  selectedOpv: _opvCtrl.text.trim(),
                  onOpvChanged: (value) =>
                      setState(() => _opvCtrl.text = value?.trim() ?? ''),
                  onSucChanged: (value) => setState(() {
                    _sucCtrl.text = value?.trim() ?? '';
                    if (isAdmin) _opvCtrl.clear();
                  }),
                  onSearch: _applyFilters,
                  onClear: _clearFilters,
                ),
                const SizedBox(height: 12),
                _CotizacionesTable(
                  cotizaciones: cotizaciones,
                  selected: _selected,
                  onSelect: (c) {
                    setState(() => _selected = c);
                    if (_isEstadoPagado(c.esta)) {
                      final tipotran =
                          (c.aut ?? '').trim().toUpperCase() == 'CA'
                          ? 'CA'
                          : 'VF';
                      final rqfac = (c.reqf ?? 0) == 1 ? '1' : '0';
                      final uri = Uri(
                        path:
                            '/punto-venta/cotizaciones/${Uri.encodeComponent(c.idfol)}/pago',
                        queryParameters: {'tipotran': tipotran, 'rqfac': rqfac},
                      );
                      context.go(uri.toString());
                      return;
                    }
                    context.go(
                      '/punto-venta/cotizaciones/${Uri.encodeComponent(c.idfol)}/detalle',
                    );
                  },
                  onDelete: _canUpdate
                      ? (c) => _confirmDelete(context, ref, c)
                      : null,
                ),
              ],
            ),
          ),
          error: (e, _) => Center(child: Text('Error: $e')),
          loading: () => const Center(child: CircularProgressIndicator()),
        ),
      ),
    );
  }

  void _applyFilters() {
    final suc = _sucCtrl.text.trim();
    final opv = _selectedOpv();
    final next = CotizacionesPanelQuery(
      suc: suc,
      opv: opv,
      search: _searchCtrl.text.trim(),
    );
    setState(() {
      _selected = null;
      _query = next;
    });
    ref.read(cotizacionesPanelQueryProvider.notifier).state = next;
  }

  void _clearFilters() {
    final isAdmin = _isAdmin;
    setState(() {
      _searchCtrl.clear();
      if (isAdmin) {
        _sucCtrl.clear();
        _opvCtrl.clear();
      } else {
        _sucCtrl.text = (_userSuc ?? '').trim();
        _opvCtrl.text = (_userOpv ?? '').trim();
      }
      _selected = null;
      _query = CotizacionesPanelQuery(
        suc: _sucCtrl.text.trim(),
        opv: _selectedOpv(),
      );
    });
    ref.read(cotizacionesPanelQueryProvider.notifier).state = _query;
  }

  bool _isEstadoPagado(String? value) {
    final estado = (value ?? '').trim().toUpperCase();
    return estado == 'PAGADO' || estado == 'TRANSMITIR';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    PvCtrFolAsvrModel model,
  ) async {
    if (!_isEstadoPendiente(model.esta)) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Anular cotización'),
        content: Text(
          '¿Deseas cambiar a ANULADO la cotización ${model.idfol}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Anular'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(cotizacionesApiProvider).updateCotizacion(
        model.idfol,
        const {'ESTA': 'ANULADO'},
      );
      ref.invalidate(cotizacionesListProvider);
      ref.invalidate(cotizacionProvider(model.idfol));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo anular la cotización: $e')),
      );
    }
  }

  Future<void> _confirmCreate(BuildContext context, WidgetRef ref) async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final userId = ref.read(authControllerProvider).userId;
      if (userId == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo identificar al usuario. Inicia sesión nuevamente.',
              ),
            ),
          );
        }
        return;
      }
      final storage = CotizacionCreacionStorage();
      final previous = await storage.load(userId);
      if (!context.mounted) return;
      if (previous != null) {
        final action = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Solicitud sin confirmar'),
            content: Text(
              'Hay una solicitud anterior para ${previous.suc}, operador ${previous.opv} y cliente ${previous.cliente}. Recupera su resultado para evitar duplicados. Si ya revisaste la lista, puedes descartarla.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'discard'),
                child: const Text('Ya revisé; descartar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, 'recover'),
                child: const Text('Recuperar'),
              ),
            ],
          ),
        );
        if (action == 'discard') {
          await storage.clear(userId);
          if (context.mounted) ref.invalidate(cotizacionesListProvider);
        } else if (action == 'recover' && context.mounted) {
          await _sendPending(context, ref, storage, userId, previous);
        }
        return;
      }
      await _confirmNewCreate(context, ref, storage, userId);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo preparar la recuperación de la solicitud. Revisa el almacenamiento del navegador.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _confirmNewCreate(
    BuildContext context,
    WidgetRef ref,
    CotizacionCreacionStorage storage,
    int userId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva cotización'),
        content: const Text('¿Seguro que deseas generar una nueva cotización?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Generar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    final suc = _sucCtrl.text.trim();
    final opv = _selectedOpv();

    if (suc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Debe seleccionar una sucursal para crear la cotización.',
          ),
        ),
      );
      return;
    }
    if (opv.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe seleccionar un usuario (OPV / Supervisor).'),
        ),
      );
      return;
    }

    final cliente = await _pickClienteParaNuevaCotizacion(
      context,
      ref,
      suc: suc,
    );
    if (cliente == null) return;
    if (!context.mounted) return;
    final terminal = _resolveTerminalName(opv: opv, suc: suc);
    final pending = CotizacionCreacionPendiente(
      requestId: const Uuid().v4(),
      suc: suc,
      opv: opv,
      terminal: terminal,
      cliente: cliente.idc.toInt(),
    );
    await storage.save(userId, pending);
    if (!context.mounted) return;
    await _sendPending(context, ref, storage, userId, pending);
  }

  Future<void> _sendPending(
    BuildContext context,
    WidgetRef ref,
    CotizacionCreacionStorage storage,
    int userId,
    CotizacionCreacionPendiente pending,
  ) async {
    late final PvCtrFolAsvrModel created;
    try {
      created = await ref
          .read(cotizacionesApiProvider)
          .createCotizacionAuto(
            ter: pending.terminal,
            suc: pending.suc,
            opv: pending.opv,
            cliente: pending.cliente,
            requestId: pending.requestId,
          );
    } catch (e) {
      if (!context.mounted) return;
      final unknown =
          e is DioException &&
          (e.response == null || (e.response?.statusCode ?? 0) >= 500);
      if (unknown) ref.invalidate(cotizacionesListProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            unknown
                ? 'No se confirmó la creación. Revisa la lista antes de volver a intentar.${e.response != null ? ' ${apiErrorMessage(e, fallback: '')}' : ''}'
                : apiErrorMessage(
                    e,
                    fallback: 'No se pudo crear la cotización.',
                  ),
          ),
        ),
      );
      return;
    }

    try {
      await storage.clear(userId);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cotización creada. La solicitud pendiente sigue guardada en este navegador; puedes recuperarla sin duplicarla.',
            ),
          ),
        );
      }
    }

    ref.invalidate(cotizacionesListProvider);
    if (!context.mounted) return;
    context.go(
      '/punto-venta/cotizaciones/${Uri.encodeComponent(created.idfol)}/detalle',
    );
  }

  String _resolveTerminalName({required String opv, required String suc}) {
    final systemName = getTerminalName().trim();
    if (systemName.isNotEmpty) return systemName;
    final opvContext = opv.trim();
    if (opvContext.isNotEmpty) return opvContext;
    final sucContext = suc.trim();
    if (sucContext.isNotEmpty) return sucContext;
    final userOpv = (_userOpv ?? '').trim();
    if (userOpv.isNotEmpty) return userOpv;
    final userSuc = (_userSuc ?? '').trim();
    if (userSuc.isNotEmpty) return userSuc;
    return 'APP';
  }

  Future<FactClientShpModel?> _pickClienteParaNuevaCotizacion(
    BuildContext context,
    WidgetRef ref, {
    required String suc,
  }) async {
    final sucNormalized = suc.trim().toUpperCase();
    try {
      final clientes = await ref
          .read(clientesApiProvider)
          .fetchClientes(suc: sucNormalized);
      final bySuc =
          clientes.where((c) {
            return (c.suc ?? '').trim().toUpperCase() == sucNormalized;
          }).toList()..sort(
            (a, b) => a.razonSocialReceptor.trim().toLowerCase().compareTo(
              b.razonSocialReceptor.trim().toLowerCase(),
            ),
          );

      if (bySuc.isEmpty) {
        if (!context.mounted) return null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No hay clientes disponibles para la sucursal $sucNormalized.',
            ),
          ),
        );
        return null;
      }

      if (!context.mounted) return null;
      return await showDialog<FactClientShpModel>(
        context: context,
        builder: (_) =>
            _ClientePickerDialog(clientes: bySuc, suc: sucNormalized),
      );
    } catch (e) {
      if (!context.mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudieron cargar clientes: $e')),
      );
      return null;
    }
  }

  Future<void> _loadUserContext() async {
    final request = ++_scopeRequest;
    if (mounted && (_contextReady || _scopeError)) {
      setState(() {
        _contextReady = false;
        _scopeError = false;
        _canCreate = false;
        _canUpdate = false;
        _branches = const [];
        _selected = null;
      });
    }
    try {
      final scope = await ref.read(cotizacionesApiProvider).fetchAlcance();
      if (!mounted || request != _scopeRequest) return;
      final total = scope['accesoTotal'] == true;
      final branches = List<String>.from(scope['sucursales'] as List);
      final suc = (scope['suc'] as String).trim();
      final opv = (scope['opv'] as String).trim();
      if (opv.isEmpty || (!total && !branches.contains(suc))) {
        throw StateError('Alcance incompleto');
      }
      final currentSuc = _sucCtrl.text.trim();
      final selectedSuc = total || branches.contains(currentSuc)
          ? currentSuc
          : suc;
      final selectedOpv = total ? _opvCtrl.text.trim() : opv;
      final nextQuery = CotizacionesPanelQuery(
        suc: selectedSuc,
        opv: selectedOpv,
        search: _searchCtrl.text.trim(),
      );
      setState(() {
        _isAdmin = total;
        _branches = branches;
        _canCreate = scope['canCreate'] == true;
        _canUpdate = scope['canUpdate'] == true;
        _userSuc = suc;
        _sucCtrl.text = selectedSuc;
        _userOpv = opv;
        _opvCtrl.text = selectedOpv;
        _query = nextQuery;
        _selected = null;
        _contextReady = true;
        _scopeError = false;
      });
      ref.read(cotizacionesPanelQueryProvider.notifier).state = nextQuery;
    } catch (_) {
      if (mounted && request == _scopeRequest) {
        setState(() {
          _contextReady = false;
          _scopeError = true;
          _canCreate = false;
          _canUpdate = false;
          _branches = const [];
        });
      }
    }
  }

  Future<void> _refreshAccessContext() async {
    await _loadUserContext();
    if (!mounted || !_contextReady) return;

    ref.invalidate(cotizacionesListProvider);
    ref.invalidate(cotizacionesOperadoresProvider);
    try {
      await ref.read(cotizacionesListProvider.future);
    } catch (_) {
      // The watched provider renders its own error state.
    }
  }

  void _reloadAfterPermissionChange() => _refreshAccessContext();

  String _selectedOpv() {
    final explicit = _opvCtrl.text.trim();
    if (explicit.isNotEmpty) return explicit;
    if (_isAdmin) return '';
    return (_userOpv ?? '').trim();
  }

  bool _isEstadoPendiente(String? value) {
    return (value ?? '').trim().toUpperCase() == 'PENDIENTE';
  }
}

class _TopFilters extends ConsumerWidget {
  const _TopFilters({
    required this.opvCtrl,
    required this.sucCtrl,
    required this.searchCtrl,
    required this.onSearch,
    required this.onClear,
    required this.onSucChanged,
    required this.isAdmin,
    required this.branches,
    required this.hasUserOpv,
    required this.hasUserSuc,
    required this.selectedOpv,
    required this.onOpvChanged,
  });

  final TextEditingController opvCtrl;
  final TextEditingController sucCtrl;
  final TextEditingController searchCtrl;
  final VoidCallback onSearch;
  final VoidCallback onClear;
  final ValueChanged<String?> onSucChanged;
  final bool isAdmin;
  final List<String> branches;
  final bool hasUserOpv;
  final bool hasUserSuc;
  final String selectedOpv;
  final ValueChanged<String?> onOpvChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sucAsync = isAdmin
        ? ref.watch(sucursalesForFrontProvider('PV_CAJAS'))
        : null;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 16,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (isAdmin)
              AdminOpvSelector(
                operadores: ref.watch(cotizacionesOperadoresProvider),
                suc: sucCtrl.text,
                selectedOpv: selectedOpv,
                onOpvChanged: onOpvChanged,
              )
            else
              _SmallField(
                label: 'OPV',
                controller: opvCtrl,
                enabled: !hasUserOpv,
              ),
            if (!isAdmin && branches.length > 1)
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(sucCtrl.text),
                  initialValue: sucCtrl.text,
                  items: [
                    for (final code in branches)
                      DropdownMenuItem(value: code, child: Text(code)),
                  ],
                  onChanged: onSucChanged,
                  decoration: const InputDecoration(labelText: 'Sucursal'),
                ),
              )
            else if (!isAdmin)
              _SmallField(
                label: 'Sucursal',
                controller: sucCtrl,
                enabled: !hasUserSuc,
              ),
            if (isAdmin)
              SizedBox(
                width: 200,
                child: sucAsync!.when(
                  data: (sucursales) {
                    final items = <DropdownMenuItem<String>>[];
                    for (var i = 0; i < sucursales.length; i++) {
                      final s = sucursales[i];
                      final label = (s.desc?.trim().isNotEmpty == true)
                          ? '${s.suc} - ${s.desc}'
                          : s.suc;
                      items.add(
                        DropdownMenuItem(value: s.suc, child: Text(label)),
                      );
                    }
                    final selected = sucCtrl.text.trim();
                    final value = items.any((i) => i.value == selected)
                        ? selected
                        : null;
                    return DropdownButtonFormField<String>(
                      initialValue: value,
                      isExpanded: true,
                      items: items,
                      onChanged: onSucChanged,
                      decoration: const InputDecoration(
                        labelText: 'Sucursal',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    );
                  },
                  loading: () => _SmallField(
                    label: 'Sucursal',
                    controller: sucCtrl,
                    enabled: false,
                  ),
                  error: (e, _) => _SmallField(
                    label: 'Sucursal',
                    controller: sucCtrl,
                    enabled: false,
                  ),
                ),
              ),
            SizedBox(
              width: 520,
              child: TextField(
                controller: searchCtrl,
                decoration: const InputDecoration(
                  labelText: 'Buscar folio / CLIEN / razón social / OPV',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => onSearch(),
              ),
            ),
            IconButton(
              tooltip: 'Buscar',
              onPressed: onSearch,
              icon: const Icon(Icons.search),
            ),
            IconButton(
              tooltip: 'Limpiar',
              onPressed: onClear,
              icon: const Icon(Icons.clear),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallField extends StatelessWidget {
  const _SmallField({
    required this.label,
    required this.controller,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: TextField(
        controller: controller,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

class _CotizacionesTable extends StatelessWidget {
  const _CotizacionesTable({
    required this.cotizaciones,
    required this.selected,
    required this.onSelect,
    required this.onDelete,
  });

  final List<PvCtrFolAsvrModel> cotizaciones;
  final PvCtrFolAsvrModel? selected;
  final ValueChanged<PvCtrFolAsvrModel> onSelect;
  final ValueChanged<PvCtrFolAsvrModel>? onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: SizedBox(
        height: 420,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            child: DataTable(
              showCheckboxColumn: false,
              headingRowHeight: 40,
              dataRowMinHeight: 42,
              dataRowMaxHeight: 48,
              horizontalMargin: 12,
              columnSpacing: 20,
              columns: const [
                DataColumn(
                  label: Text(
                    'SUC',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'OPV',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'OPVM',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'IDFOL',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'IDFOLINICIAL',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'ORIGEN_AUT',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'FCN',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'TRA',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'CLIEN',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Razón social receptor',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Estado',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Importe',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataColumn(label: Text('Acciones')),
              ],
              rows: cotizaciones.map((c) {
                final selectedRow = selected?.idfol == c.idfol;
                final razonSocial = (c.razonSocialReceptor ?? '').trim();
                return DataRow(
                  selected: selectedRow,
                  onSelectChanged: (_) => onSelect(c),
                  cells: [
                    DataCell(_cellText(c.suc ?? '-')),
                    DataCell(_cellText(c.opv ?? '-')),
                    DataCell(_cellText(c.opvm ?? '-')),
                    DataCell(_cellText(c.idfol)),
                    DataCell(_cellText(c.idfolinicial ?? '-')),
                    DataCell(_cellText((c.origenAut ?? '-').toUpperCase())),
                    DataCell(_cellText(formatCotizacionDate(c.fcn))),
                    DataCell(_cellText(c.tra ?? '-')),
                    DataCell(_cellText(c.clien?.toString() ?? '-')),
                    DataCell(
                      _cellText(razonSocial.isEmpty ? '-' : razonSocial),
                    ),
                    DataCell(_cellText(c.esta ?? '-')),
                    DataCell(
                      _cellText(_formatMoney(c.impt), align: TextAlign.right),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: _isEstadoPendiente(c.esta)
                                ? 'Anular'
                                : 'Disponible solo en PENDIENTE',
                            onPressed:
                                onDelete != null && _isEstadoPendiente(c.esta)
                                ? () => onDelete?.call(c)
                                : null,
                            icon: const Icon(Icons.delete_outline, size: 18),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cellText(String value, {TextAlign align = TextAlign.left}) {
    return Text(
      value,
      textAlign: align,
      softWrap: false,
      overflow: TextOverflow.visible,
    );
  }

  String _formatMoney(double? value) {
    if (value == null) return '-';
    return '\$${value.toStringAsFixed(2)}';
  }

  bool _isEstadoPendiente(String? value) {
    return (value ?? '').trim().toUpperCase() == 'PENDIENTE';
  }
}

class _ClientePickerDialog extends StatefulWidget {
  const _ClientePickerDialog({required this.clientes, required this.suc});

  final List<FactClientShpModel> clientes;
  final String suc;

  @override
  State<_ClientePickerDialog> createState() => _ClientePickerDialogState();
}

class _ClientePickerDialogState extends State<_ClientePickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  FactClientShpModel? _selected;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter(widget.clientes, _searchCtrl.text);
    return AlertDialog(
      title: Text('Seleccionar cliente - SUC ${widget.suc}'),
      content: SizedBox(
        width: 760,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Buscar por IDC, nombre o RFC',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('Sin resultados'))
                  : RadioGroup<double>(
                      groupValue: _selected?.idc,
                      onChanged: (value) {
                        if (value == null) return;
                        for (final item in filtered) {
                          if (item.idc == value) {
                            setState(() => _selected = item);
                            return;
                          }
                        }
                      },
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final c = filtered[index];
                          final selected = _selected?.idc == c.idc;
                          return ListTile(
                            dense: true,
                            selected: selected,
                            onTap: () => setState(() => _selected = c),
                            leading: Radio<double>(value: c.idc),
                            title: Text(
                              '${c.idc.toInt()} - ${c.razonSocialReceptor}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              'RFC: ${c.rfcReceptor}${(c.suc ?? '').trim().isEmpty ? '' : ' | SUC: ${c.suc}'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.of(context).pop(_selected),
          child: const Text('Seleccionar'),
        ),
      ],
    );
  }

  List<FactClientShpModel> _filter(List<FactClientShpModel> input, String raw) {
    final term = raw.trim().toLowerCase();
    if (term.isEmpty) return input;
    return input.where((c) {
      final byId = c.idc.toString().toLowerCase().contains(term);
      final byName = c.razonSocialReceptor.toLowerCase().contains(term);
      final byRfc = c.rfcReceptor.toLowerCase().contains(term);
      return byId || byName || byRfc;
    }).toList();
  }
}
