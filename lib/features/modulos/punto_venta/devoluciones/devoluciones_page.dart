import 'package:flutter/material.dart';
import 'package:ioe_app/core/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/features/masterdata/access/access_permission_refresh.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/admin_opv_selector.dart';

import 'devoluciones_models.dart';
import 'devoluciones_providers.dart';

class DevolucionesPage extends ConsumerStatefulWidget {
  const DevolucionesPage({super.key});

  @override
  ConsumerState<DevolucionesPage> createState() => _DevolucionesPageState();
}

class _DevolucionesPageState extends ConsumerState<DevolucionesPage> {
  final _searchCtrl = TextEditingController();
  final _sucCtrl = TextEditingController();
  final _opvCtrl = TextEditingController();

  bool _isAdmin = false;
  bool _canCreate = false;
  bool _canUpdate = false;
  bool _scopeError = false;
  List<String> _branches = const [];
  String? _userSuc;
  String? _userOpv;
  bool _contextReady = false;
  int _scopeRequest = 0;
  DevolucionPanelItem? _selected;
  DevolucionesPanelQuery _query = const DevolucionesPanelQuery();

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _sucCtrl.dispose();
    _opvCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    listenForPermissionReload(
      ref,
      devolucionesCrudProvider,
      _reloadAfterPermissionChange,
    );
    if (_scopeError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel de devoluciones')),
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

    final panelAsync = ref.watch(devolucionesPanelProvider(_query));
    final isAdmin = _isAdmin;
    final hasUserSuc = (_userSuc ?? '').trim().isNotEmpty;
    final hasUserOpv = (_userOpv ?? '').trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel de devoluciones'),
        actions: [
          IconButton(
            onPressed: _refreshAccessContext,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refrescar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _canCreate ? _showCreateDialog : null,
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
        child: panelAsync.when(
          data: (items) => RefreshIndicator(
            onRefresh: () async {
              await _refreshAccessContext();
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _TopFilters(
                  isAdmin: isAdmin,
                  branches: _branches,
                  hasUserSuc: hasUserSuc,
                  hasUserOpv: hasUserOpv,
                  searchCtrl: _searchCtrl,
                  sucCtrl: _sucCtrl,
                  opvCtrl: _opvCtrl,
                  selectedOpv: _opvCtrl.text.trim(),
                  onOpvChanged: (value) =>
                      setState(() => _opvCtrl.text = value?.trim() ?? ''),
                  onSearch: _applyFilters,
                  onClear: _clearFilters,
                  onSucChanged: (value) => setState(() {
                    _sucCtrl.text = value?.trim() ?? '';
                    if (isAdmin) _opvCtrl.clear();
                  }),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: constraints.maxWidth < 1492
                            ? 1492
                            : constraints.maxWidth,
                        child: _PanelTable(
                          rows: items,
                          selected: _selected,
                          onSelect: _handleRowSelect,
                          onAnular: _canUpdate ? _confirmAnular : null,
                        ),
                      ),
                    );
                  },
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
    setState(() {
      _selected = null;
      _query = DevolucionesPanelQuery(
        suc: suc,
        opv: opv,
        search: _searchCtrl.text.trim(),
      );
    });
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
      }
      _selected = null;
      _query = DevolucionesPanelQuery(
        suc: _sucCtrl.text.trim(),
        opv: _selectedOpv(),
      );
    });
  }

  Future<void> _showCreateDialog() async {
    final createdIdfolDev = await showDialog<String>(
      context: context,
      builder: (_) => _CreateDevolucionDialog(query: _query),
    );

    if (!mounted || createdIdfolDev == null) return;
    ref.invalidate(devolucionesPanelProvider(_query));
    context.go(
      '/punto-venta/devoluciones/${Uri.encodeComponent(createdIdfolDev)}',
    );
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
      final scope = await ref.read(devolucionesApiProvider).fetchAlcance();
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
      setState(() {
        _isAdmin = total;
        _branches = branches;
        _canCreate = scope['canCreate'] == true;
        _canUpdate = scope['canUpdate'] == true;
        _userSuc = suc;
        _sucCtrl.text = selectedSuc;
        _userOpv = opv;
        _opvCtrl.text = selectedOpv;
        _query = DevolucionesPanelQuery(
          suc: selectedSuc,
          opv: selectedOpv,
          search: _searchCtrl.text.trim(),
        );
        _selected = null;
        _contextReady = true;
        _scopeError = false;
      });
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
    ref.invalidate(devolucionesOperadoresProvider);
    await _loadUserContext();
    if (!mounted || !_contextReady) return;

    final query = _query;
    ref.invalidate(devolucionesPanelProvider(query));
    try {
      await ref.read(devolucionesPanelProvider(query).future);
    } catch (_) {
      // The watched provider renders its own error state.
    }
  }

  void _reloadAfterPermissionChange() {
    _refreshAccessContext();
  }

  String _selectedOpv() {
    final explicit = _opvCtrl.text.trim();
    if (explicit.isNotEmpty) return explicit;
    if (_isAdmin) return '';
    return (_userOpv ?? '').trim();
  }

  bool _isEstadoPagado(String? value) {
    final estado = (value ?? '').trim().toUpperCase();
    return estado == 'PAGADO' || estado == 'TRANSMITIR';
  }

  bool _isEstadoPendiente(String? value) {
    final estado = (value ?? '').trim().toUpperCase();
    return estado == 'PENDIENTE';
  }

  Future<void> _confirmAnular(DevolucionPanelItem item) async {
    if (!_isEstadoPendiente(item.esta)) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Anular devolución'),
        content: Text('¿Deseas cambiar a ANULADO la devolución ${item.idfol}?'),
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
      await ref
          .read(devolucionesApiProvider)
          .updateEstado(idfol: item.idfol, esta: 'ANULADO');
      if (!mounted) return;
      setState(() => _selected = null);
      ref.invalidate(devolucionesPanelProvider(_query));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            apiErrorMessage(e, fallback: 'No se pudo anular la devolución'),
          ),
        ),
      );
    }
  }

  Future<void> _handleRowSelect(DevolucionPanelItem item) async {
    setState(() => _selected = item);
    final idfolDev = Uri.encodeComponent(item.idfol);
    if (_isEstadoPagado(item.esta)) {
      context.go('/punto-venta/devoluciones/$idfolDev/pago');
      return;
    }

    try {
      final detalle = await ref
          .read(devolucionesApiProvider)
          .fetchDetalle(item.idfol);
      if (!mounted) return;
      final hasSelectedLines =
          detalle.summary.linesSelected > 0 ||
          detalle.lines.any((line) => (line.ctdd ?? 0) > 0);
      if (_canUpdate && hasSelectedLines) {
        context.go('/punto-venta/devoluciones/$idfolDev/detalle');
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage(
                e,
                fallback: 'No se pudo validar el detalle de la devolución',
              ),
            ),
          ),
        );
      }
    }

    if (!mounted) return;
    context.go('/punto-venta/devoluciones/$idfolDev');
  }
}

class _CreateDevolucionDialog extends ConsumerStatefulWidget {
  const _CreateDevolucionDialog({required this.query});

  final DevolucionesPanelQuery query;

  @override
  ConsumerState<_CreateDevolucionDialog> createState() =>
      _CreateDevolucionDialogState();
}

class _CreateDevolucionDialogState
    extends ConsumerState<_CreateDevolucionDialog> {
  final _idfolCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _idfolCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva devolución'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _idfolCtrl,
              enabled: !_loading,
              decoration: const InputDecoration(
                labelText: 'IDFOL original',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passCtrl,
              enabled: !_loading,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Contraseña supervisor',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(_errorText!, style: TextStyle(color: Colors.red.shade700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Devolver'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final idfolOrig = _idfolCtrl.text.trim();
    final authPassword = _passCtrl.text;
    if (idfolOrig.isEmpty || authPassword.trim().isEmpty) {
      setState(() {
        _errorText = 'Capture folio y contraseña de supervisor';
      });
      return;
    }

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final detail = await ref
          .read(devolucionesApiProvider)
          .createDevolucion(idfolOrig: idfolOrig, authPassword: authPassword);
      ref.invalidate(devolucionesPanelProvider(widget.query));
      if (!mounted) return;
      Navigator.of(context).pop(detail.header.idfolDev);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = apiErrorMessage(
          e,
          fallback: 'No se pudo crear la devolución',
        );
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }
}

class _TopFilters extends ConsumerWidget {
  const _TopFilters({
    required this.isAdmin,
    required this.branches,
    required this.hasUserSuc,
    required this.hasUserOpv,
    required this.searchCtrl,
    required this.sucCtrl,
    required this.opvCtrl,
    required this.onSearch,
    required this.onClear,
    required this.onSucChanged,
    required this.selectedOpv,
    required this.onOpvChanged,
  });

  final bool isAdmin;
  final List<String> branches;
  final bool hasUserSuc;
  final bool hasUserOpv;
  final TextEditingController searchCtrl;
  final TextEditingController sucCtrl;
  final TextEditingController opvCtrl;
  final VoidCallback onSearch;
  final VoidCallback onClear;
  final ValueChanged<String?> onSucChanged;
  final String selectedOpv;
  final ValueChanged<String?> onOpvChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sucsAsync = isAdmin ? ref.watch(sucursalesForFrontProvider('PV_CAJAS')) : null;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (isAdmin)
              SizedBox(
                width: 220,
                child: sucsAsync!.when(
                  data: (sucursales) {
                    final items = sucursales
                        .map(
                          (s) => DropdownMenuItem<String>(
                            value: s.suc,
                            child: Text(
                              (s.desc?.trim().isNotEmpty == true)
                                  ? '${s.suc} - ${s.desc}'
                                  : s.suc,
                            ),
                          ),
                        )
                        .toList();
                    final selected = sucCtrl.text.trim();
                    final value = items.any((item) => item.value == selected)
                        ? selected
                        : null;
                    return DropdownButtonFormField<String>(
                      initialValue: value,
                      isExpanded: true,
                      items: items,
                      onChanged: onSucChanged,
                      decoration: const InputDecoration(
                        labelText: 'Sucursal',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    );
                  },
                  loading: () => _SmallField(
                    label: 'Sucursal',
                    controller: sucCtrl,
                    enabled: false,
                  ),
                  error: (_, _) => _SmallField(
                    label: 'Sucursal',
                    controller: sucCtrl,
                    enabled: false,
                  ),
                ),
              )
            else if (branches.length > 1)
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
            else
              _SmallField(
                label: 'Sucursal',
                controller: sucCtrl,
                enabled: !hasUserSuc,
              ),
            if (isAdmin)
              AdminOpvSelector(
                operadores: ref.watch(devolucionesOperadoresProvider),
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
            SizedBox(
              width: 360,
              child: TextField(
                controller: searchCtrl,
                decoration: const InputDecoration(
                  labelText: 'Buscar folio / cliente',
                  border: OutlineInputBorder(),
                  isDense: true,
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
    required this.enabled,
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
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

class _PanelTable extends StatelessWidget {
  const _PanelTable({
    required this.rows,
    required this.selected,
    required this.onSelect,
    required this.onAnular,
  });

  final List<DevolucionPanelItem> rows;
  final DevolucionPanelItem? selected;
  final ValueChanged<DevolucionPanelItem> onSelect;
  final ValueChanged<DevolucionPanelItem>? onAnular;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Column(
        children: [
          Container(
            color: Colors.grey.shade200,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: const Row(
              children: [
                SizedBox(
                  width: 220,
                  child: Text(
                    'Folio',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: Text(
                    'Folio inicial',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: Text(
                    'Folio origen',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: Text(
                    'SUC',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    'AUT',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    'ORIGEN_AUT',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: Text(
                    'Estado',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    'Importe',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: Text(
                    'Cliente',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(width: 44, child: Text('')),
              ],
            ),
          ),
          const Divider(height: 1),
          SizedBox(
            height: 430,
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final item = rows[index];
                final selectedRow = selected?.idfol == item.idfol;
                final canAnular =
                    onAnular != null && _isEstadoPendiente(item.esta);
                return InkWell(
                  onTap: () => onSelect(item),
                  child: Container(
                    color: selectedRow ? Colors.blue.shade50 : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 220,
                          child: Text(
                            item.idfol,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: Text(
                            item.idfolinicial ?? '-',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: Text(
                            item.idfolorig ?? '-',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: 80, child: Text(item.suc ?? '-')),
                        SizedBox(width: 120, child: Text(item.aut ?? '-')),
                        SizedBox(
                          width: 120,
                          child: Text((item.origenAut ?? '-').toUpperCase()),
                        ),
                        SizedBox(
                          width: 140,
                          child: Text(
                            item.esta ?? '-',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: 120, child: Text(_money(item.impt))),
                        SizedBox(
                          width: 220,
                          child: Text(
                            item.razonSocialReceptor ?? '-',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: IconButton(
                            tooltip: canAnular
                                ? 'Anular'
                                : onAnular == null
                                ? 'Sin permiso de actualización'
                                : 'Disponible solo en PENDIENTE',
                            onPressed: canAnular
                                ? () => onAnular?.call(item)
                                : null,
                            icon: const Icon(Icons.delete_outline, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _money(double? value) {
    if (value == null) return '-';
    return '\$${value.toStringAsFixed(2)}';
  }

  bool _isEstadoPendiente(String? value) {
    final estado = (value ?? '').trim().toUpperCase();
    return estado == 'PENDIENTE';
  }
}
