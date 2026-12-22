import '../../home/home_providers.dart';
import '../users/users_providers.dart';
import 'package:ioe_app/features/masterdata/access/access_policy.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'access_models.dart';
import 'access_providers.dart';

void _invalidateAccess(ProviderContainer container) {
  container.invalidate(effectiveFrontCrudPermissionProvider);
  container.invalidate(homeModulesProvider);
}

class GruposFrontPage extends ConsumerWidget {
  const GruposFrontPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canWrite = ref.watch(usersAdminCapabilityProvider).asData?.value == true;
    final gruposAsync = ref.watch(frontGruposProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Grupos (Front)'),
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(frontGruposProvider),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refrescar',
          ),
        ],
      ),
      floatingActionButton: !canWrite ? null : FloatingActionButton(
        onPressed: () => _GrupoFrontForm.show(context, ref),
        child: const Icon(Icons.add),
      ),
      body: gruposAsync.when(
        data: (items) => _GruposFrontList(items: items, ref: ref),
        error: (e, _) => Center(child: Text('Error: $e')),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _GruposFrontList extends StatefulWidget {
  const _GruposFrontList({required this.items, required this.ref});

  final List<AccessGrupoFront> items;
  final WidgetRef ref;

  @override
  State<_GruposFrontList> createState() => _GruposFrontListState();
}

class _GruposFrontListState extends State<_GruposFrontList> {
  final _searchCtrl = TextEditingController();
  String _searchApplied = '';
  String _status = 'TODOS';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(AccessGrupoFront grupo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar eliminación'),
        content: Text('¿Eliminar grupo ${grupo.nombre}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await widget.ref.read(accessApiProvider).deleteFrontGrupo(grupo.id);
      _invalidateAccess(container);
      if (!mounted) return;
      widget.ref.invalidate(frontGruposProvider);
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 409) {
        _invalidateAccess(container);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _assignModules(AccessGrupoFront grupo) async {
    final api = widget.ref.read(accessApiProvider);
    final allMods = await widget.ref.read(frontModulosProvider.future);
    allMods.sort((a, b) {
      final deptoA = (a.depto ?? 'SIN DEPTO').trim().toUpperCase();
      final deptoB = (b.depto ?? 'SIN DEPTO').trim().toUpperCase();
      final deptoCompare = deptoA.compareTo(deptoB);
      if (deptoCompare != 0) return deptoCompare;
      return a.codigo.compareTo(b.codigo);
    });
    widget.ref.invalidate(frontGroupModulesProvider(grupo.id));
    final assigned = await widget.ref.read(
      frontGroupModulesProvider(grupo.id).future,
    );

    final selected = assigned.map((e) => e.id).toSet();
    var selectedDepto = 'TODOS';
    final deptoOptions =
        <String>{
          'TODOS',
          ...allMods.map((mod) {
            final depto = (mod.depto ?? '').trim();
            return depto.isEmpty ? 'SIN DEPTO' : depto.toUpperCase();
          }),
        }.toList()..sort((a, b) {
          if (a == 'TODOS') return -1;
          if (b == 'TODOS') return 1;
          if (a == 'SIN DEPTO') return 1;
          if (b == 'SIN DEPTO') return -1;
          return a.compareTo(b);
        });

    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Asignar módulos a ${grupo.nombre}'),
        content: StatefulBuilder(
          builder: (ctx, setState) {
            final filteredMods = allMods
                .where((mod) {
                  if (selectedDepto == 'TODOS') return true;
                  final depto = (mod.depto ?? '').trim();
                  final normalized = depto.isEmpty
                      ? 'SIN DEPTO'
                      : depto.toUpperCase();
                  return normalized == selectedDepto;
                })
                .toList(growable: false);

            return SizedBox(
              width: 1000,
              height: 560,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey(selectedDepto),
                    initialValue: selectedDepto,
                    decoration: const InputDecoration(
                      labelText: 'Filtrar por departamento',
                      border: OutlineInputBorder(),
                    ),
                    items: deptoOptions
                        .map(
                          (depto) => DropdownMenuItem(
                            value: depto,
                            child: Text(depto),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) {
                      setState(() => selectedDepto = value ?? 'TODOS');
                    },
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filteredMods.isEmpty
                        ? const Center(
                            child: Text(
                              'No hay módulos para el departamento seleccionado.',
                            ),
                          )
                        : ListView(
                            children: [
                              for (final mod in filteredMods)
                                CheckboxListTile(
                                  value: selected.contains(mod.id),
                                  title: Text('${mod.codigo} - ${mod.nombre}'),
                                  subtitle: Text(
                                    '${(mod.depto ?? '').trim().isEmpty ? 'SIN DEPTO' : mod.depto!.trim().toUpperCase()} · ${mod.activo ? 'Activo' : 'Inactivo'}',
                                  ),
                                  onChanged: !canWriteAccess(context) ? null : (val) {
                                    setState(() {
                                      if (val == true) {
                                        selected.add(mod.id);
                                      } else {
                                        selected.remove(mod.id);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: !canWriteAccess(context) ? null : () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await api.setFrontGroupModules(
        grupo.id,
        selected.toList(),
        assigned.map((e) => e.id).toList(),
      );
      _invalidateAccess(container);
      if (!mounted) return;
      widget.ref.invalidate(frontGroupModulesProvider(grupo.id));
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 409) {
        _invalidateAccess(container);
      }
      if (!mounted) return;
      widget.ref.invalidate(frontGroupModulesProvider(grupo.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se guardaron los módulos: $e')),
      );
    }
  }

  Future<void> _configureCrud(AccessGrupoFront grupo) async {
    try {
      widget.ref.invalidate(frontGroupModulesProvider(grupo.id));
      final frontModules = await widget.ref.read(
        frontGroupModulesProvider(grupo.id).future,
      );
      if (!mounted) return;
      if (frontModules.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Asigna módulos Front antes de configurar CRUD.'),
          ),
        );
        return;
      }

      final candidates = await widget.ref
          .read(accessApiProvider)
          .fetchFrontCrudCandidates(grupo.id);
      if (!mounted) return;
      widget.ref.invalidate(frontCrudPermissionsProvider(grupo.id));
      final permissions = await widget.ref.read(
        frontCrudPermissionsProvider(grupo.id).future,
      );
      if (!mounted) return;

      final saved = await showDialog<_CrudDialogResult>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _FrontCrudDialog(
          groupId: grupo.id,
          groupName: grupo.nombre,
          frontModules: frontModules,
          candidates: candidates,
          permissions: permissions,
        ),
      );
      if (saved == _CrudDialogResult.saved && mounted) {
        widget.ref.invalidate(frontCrudPermissionsProvider(grupo.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Permisos CRUD guardados.')),
        );
      } else if (saved == _CrudDialogResult.stale && mounted) {
        widget.ref.invalidate(frontCrudPermissionsProvider(grupo.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El grupo cambió. Se recargaron los permisos; vuelve a abrirlos para editar.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudieron cargar los permisos CRUD: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final term = _searchApplied.trim().toLowerCase();
    final filtered = widget.items.where((g) {
      if (_status == 'ACTIVO' && !g.activo) return false;
      if (_status == 'INACTIVO' && g.activo) return false;
      if (term.isEmpty) return true;
      final text = g.nombre.toLowerCase();
      return text.contains(term);
    }).toList();

    return RefreshIndicator(
      onRefresh: () async {
        widget.ref.invalidate(frontGruposProvider);
        await widget.ref.read(frontGruposProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.all(12),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _FiltersBar(
            searchController: _searchCtrl,
            onApplySearch: () =>
                setState(() => _searchApplied = _searchCtrl.text),
            onClearSearch: () => setState(() {
              _searchCtrl.clear();
              _searchApplied = '';
              _status = 'TODOS';
            }),
            status: _status,
            onStatusChanged: (value) =>
                setState(() => _status = value ?? 'TODOS'),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No hay grupos para los filtros aplicados.'),
              ),
            )
          else
            for (final grupo in filtered)
              _GrupoRow(
                grupo: grupo,
                onEdit: () =>
                    _GrupoFrontForm.show(context, widget.ref, existing: grupo),
                onDelete: () => _confirmDelete(grupo),
                onAssign: () => _assignModules(grupo),
                onCrud: () => _configureCrud(grupo),
              ),
        ],
      ),
    );
  }
}

enum _CrudDialogResult { saved, stale }

class _FrontCrudDialog extends ConsumerStatefulWidget {
  const _FrontCrudDialog({
    required this.groupId,
    required this.groupName,
    required this.frontModules,
    required this.candidates,
    required this.permissions,
  });
  final int groupId;
  final String groupName;
  final List<FrontModuloRef> frontModules;
  final List<Map<String, dynamic>> candidates;
  final List<FrontCrudPermission> permissions;

  @override
  ConsumerState<_FrontCrudDialog> createState() => _FrontCrudDialogState();
}

class _FrontCrudDialogState extends ConsumerState<_FrontCrudDialog> {
  late int selectedId;
  late FrontCrudPermission selection;
  bool saving = false;
  bool preserveInactiveMaximum = false;
  int selectionRevision = 0;

  @override
  void initState() {
    super.initState();
    selectedId = widget.frontModules.first.id;
    selection = _selectionFor(selectedId);
  }

  FrontCrudPermission _selectionFor(int id) {
    final front = widget.frontModules.firstWhere((m) => m.id == id);
    final active = widget.permissions
        .where((p) => p.idModFront == id && p.activo)
        .toList();
    final source = active.isEmpty
        ? widget.permissions.where((p) => p.idModFront == id).toList()
        : active;
    return FrontCrudPermission(
      idModFront: id,
      codigoFront: front.codigo,
      nombreFront: front.nombre,
      idModulo: 0,
      codigoBackend: '',
      nombreBackend: '',
      canRead: source.any((p) => p.canRead),
      canCreate: source.any((p) => p.canCreate),
      canUpdate: source.any((p) => p.canUpdate),
      canDelete: source.any((p) => p.canDelete),
      activo: active.isNotEmpty,
    );
  }

  bool get hasUnsavedChanges {
    final initial = _selectionFor(selectedId);
    return selection.canRead != initial.canRead ||
        selection.canCreate != initial.canCreate ||
        selection.canUpdate != initial.canUpdate ||
        selection.canDelete != initial.canDelete ||
        selection.activo != initial.activo;
  }

  Map<String, dynamic>? get _selectedMapping {
    final rows = widget.candidates.where(
      (row) => row['idModFront'] == selectedId,
    );
    return rows.isEmpty ? null : rows.first;
  }

  List<Map<String, dynamic>> get backendCandidates {
    final mapping = _selectedMapping;
    if (mapping == null || mapping['activo'] != true) return [];
    final list = mapping['candidatos'];
    if (list is! List) return [];
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  List<FrontCrudPermission> get _selectedRows =>
      widget.permissions.where((p) => p.idModFront == selectedId).toList();

  int _permissionMask(FrontCrudPermission p) =>
      (p.canRead ? 1 : 0) |
      (p.canCreate ? 2 : 0) |
      (p.canUpdate ? 4 : 0) |
      (p.canDelete ? 8 : 0);

  int get _activeMaximumMask => _selectedRows
      .where((p) => p.activo)
      .fold(0, (mask, p) => mask | _permissionMask(p));

  bool get _hasDivergentActiveMaximum =>
      _selectedRows.where((p) => p.activo).map(_permissionMask).toSet().length >
      1;

  bool get _selectionPreservesActiveMaximum =>
      (_permissionMask(selection) & _activeMaximumMask) == _activeMaximumMask;

  String get _activeMaximumLabels => [
    if ((_activeMaximumMask & 1) != 0) 'R',
    if ((_activeMaximumMask & 2) != 0) 'C',
    if ((_activeMaximumMask & 4) != 0) 'U',
    if ((_activeMaximumMask & 8) != 0) 'D',
  ].join(', ');

  int get _inactiveOnlyMaximumMask =>
      _selectedRows
          .where((p) => !p.activo)
          .fold(0, (mask, p) => mask | _permissionMask(p)) &
      ~_activeMaximumMask;

  bool get _hasInactiveMaximumConflict =>
      _selectedRows.any((p) => p.activo) && _inactiveOnlyMaximumMask != 0;

  String? get _mappingBlockReason {
    final mapping = _selectedMapping;
    if (mapping == null) {
      return 'No se encontró la relación Front→Backend de este módulo. Actualiza el catálogo de permisos y vuelve a cargar; Guardar permanece deshabilitado.';
    }
    if (mapping['activo'] != true) {
      return 'El módulo Front no está activo en el catálogo de permisos. No se puede guardar CRUD.';
    }
    final rawCandidates = mapping['candidatos'];
    if (rawCandidates is! List || rawCandidates.isEmpty) {
      switch (mapping['motivoSinMapa']) {
        case 'SIN_RUTA_FRONT':
          return 'Este código no abre una pantalla desde Inicio. Vincularlo al grupo no concede permisos CRUD.';
        case 'ALIAS_PROMOCIONES':
          return 'Este acceso abre Promociones. Configura los permisos en PV_PROMO_GES.';
        case 'MENU_FACTURACION':
          return 'Este acceso abre Facturación. Configura los permisos en el módulo de facturación correspondiente.';
        case 'MENU_DATOS_MAESTROS':
          return 'Datos Maestros agrupa varias pantallas. Configura los permisos de cada módulo por separado.';
        case 'INSUMOS_PENDIENTES':
          return 'La integración de Insumos está pendiente. Los permisos actuales del grupo se conservan.';
        default:
          return 'Este Front todavía no tiene Backend en el mapa oficial. Solicita al equipo de desarrollo que valide la relación antes de configurar permisos.';
      }
    }
    final candidates = backendCandidates;
    if (candidates.length != rawCandidates.length ||
        candidates.any(
          (candidate) =>
              candidate['activo'] != true ||
              candidate['ambiguo'] == true ||
              candidate['idModulo'] == null,
        )) {
      return 'El mapa Front→Backend contiene una relación inactiva, ambigua o sin módulo resuelto. Corrige el catálogo API antes de guardar.';
    }
    final ids = candidates.map((candidate) => candidate['idModulo']).toSet();
    if (_selectedRows.any((permission) => !ids.contains(permission.idModulo))) {
      return 'Los permisos existentes incluyen un Backend ajeno al mapa actual. Concílialos en API antes de guardar para conservar el acceso.';
    }
    return null;
  }

  String get _inactiveMaximumLabels => [
    if ((_inactiveOnlyMaximumMask & 1) != 0) 'R',
    if ((_inactiveOnlyMaximumMask & 2) != 0) 'C',
    if ((_inactiveOnlyMaximumMask & 4) != 0) 'U',
    if ((_inactiveOnlyMaximumMask & 8) != 0) 'D',
  ].join(', ');

  Future<void> _preserveInactiveMaximum() async {
    final labels = _inactiveMaximumLabels;
    if (labels.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Conservar máximo histórico'),
        content: Text(
          'Permisos inactivos conservan $labels. Al confirmar, esas banderas ${selection.activo ? 'quedarán activas' : 'se conservarán inactivas'} para este grupo y se aplicarán a todos los Backend del módulo Front.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Conservar máximo'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final rows = _selectedRows;
    setState(() {
      selection = selection.copyWith(
        canRead: selection.canRead || rows.any((p) => p.canRead),
        canCreate: selection.canCreate || rows.any((p) => p.canCreate),
        canUpdate: selection.canUpdate || rows.any((p) => p.canUpdate),
        canDelete: selection.canDelete || rows.any((p) => p.canDelete),
      );
      preserveInactiveMaximum = true;
    });
  }

  bool get canSave {
    if (_mappingBlockReason != null) return false;
    if (_hasDivergentActiveMaximum && !_selectionPreservesActiveMaximum) {
      return false;
    }
    return !_hasInactiveMaximumConflict ||
        (preserveInactiveMaximum &&
            (_permissionMask(selection) & _inactiveOnlyMaximumMask) ==
                _inactiveOnlyMaximumMask);
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ref
          .read(accessApiProvider)
          .setSingleFrontCrudPermissions(
            widget.groupId,
            selectedId,
            selection,
            widget.permissions,
            preserveInactiveMaximum: preserveInactiveMaximum,
          );
      _invalidateAccess(container);
      if (mounted) {
        ref.invalidate(frontCrudPermissionsProvider(widget.groupId));
        setState(() => saving = false);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.of(context).pop(_CrudDialogResult.saved);
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 409) {
        _invalidateAccess(container);
        if (!mounted) return;
        setState(() => saving = false);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.of(context).pop(_CrudDialogResult.stale);
        return;
      }
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudieron guardar los permisos. Vuelve a cargar el grupo y verifica la configuración.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = ref.watch(usersAdminCapabilityProvider).asData?.value == true;
    return PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: Text('Permisos CRUD · ${widget.groupName}'),
      content: SizedBox(
        width: 800,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Los permisos aplican a este grupo. Las asignaciones activas por usuario sustituyen las del rol.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: ValueKey('$selectedId:$selectionRevision'),
                initialValue: selectedId,
                decoration: const InputDecoration(
                  labelText: 'Módulo Front asignado',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final front in widget.frontModules)
                    DropdownMenuItem(
                      value: front.id,
                      child: Text('${front.codigo} · ${front.nombre}'),
                    ),
                ],
                onChanged: saving
                    ? null
                    : (value) {
                        if (value == null || value == selectedId) return;
                        if (hasUnsavedChanges) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Guarda o cancela los cambios antes de cambiar de módulo.',
                              ),
                            ),
                          );
                          setState(() => selectionRevision++);
                          return;
                        }
                        setState(() {
                          selectedId = value;
                          selection = _selectionFor(value);
                          preserveInactiveMaximum = false;
                        });
                      },
              ),
              const SizedBox(height: 12),
              if (backendCandidates.isNotEmpty)
                Text(
                  'Las mismas banderas R/C/U/D se aplican a todos estos módulos Backend: '
                  '${backendCandidates.map((candidate) => candidate['codigo']).join(', ')}.',
                ),
              if (_hasInactiveMaximumConflict) ...[
                Text(
                  'Hay permisos inactivos con banderas adicionales ($_inactiveMaximumLabels). Guardar puede restaurar estas operaciones para el grupo.',
                ),
                OutlinedButton(
                  onPressed: !canWrite || saving ? null : _preserveInactiveMaximum,
                  child: const Text('Revisar y conservar máximo'),
                ),
              ],
              if (_hasDivergentActiveMaximum)
                Text(
                  'Los Backend tienen permisos distintos. Conserva el máximo activo ($_activeMaximumLabels) antes de guardar; la misma configuración se aplicará a todos.',
                ),
              if (_mappingBlockReason != null)
                Text(_mappingBlockReason!)
              else ...[
                const Text(
                  'Las banderas controlan las funciones de este módulo que ya usan estos permisos.',
                ),
                if (widget.frontModules
                        .firstWhere((m) => m.id == selectedId)
                        .codigo
                        .trim()
                        .toUpperCase() ==
                    'DAT_JAA_CAT')
                  const Text(
                    'DAT_ART valida permiso y sucursal: R para lectura, R+C para altas, R+U para cambios y R+D para bajas.',
                  ),
                if (widget.frontModules
                            .firstWhere((m) => m.id == selectedId)
                            .codigo
                            .trim()
                            .toUpperCase() ==
                        'DAT_JAO_ORD' &&
                    selection.activo &&
                    !selection.canRead &&
                    (selection.canCreate ||
                        selection.canUpdate ||
                        selection.canDelete))
                  const Text(
                    'Órdenes de trabajo requiere lectura (R) para usar sus operaciones; las banderas de escritura por sí solas no habilitan el panel.',
                  ),
                if (const {
                  'DAT_JAO_ORD_ENTREGADAS',
                  'DAT_JAO_ORD_ENVIAR',
                  'DAT_JAO_ORD_ASIGNAR',
                  'DAT_JAO_ORD_REGRESAR_TIENDA',
                  'DAT_JAO_ORD_ENTREGAR',
                }.contains(
                  widget.frontModules
                      .firstWhere((m) => m.id == selectedId)
                      .codigo
                      .trim()
                      .toUpperCase(),
                ))
                  const Text(
                    'Las acciones de Taller verifican permisos y sucursales; algunas también dependen del rol y estado de la orden.',
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    _CrudFlag(
                      label: 'Leer (R)',
                      value: selection.canRead,
                      onChanged: !canWrite || saving
                          ? null
                          : (v) => setState(() {
                              selection = selection.copyWith(canRead: v);
                              preserveInactiveMaximum = false;
                            }),
                    ),
                    _CrudFlag(
                      label: 'Crear (C)',
                      value: selection.canCreate,
                      onChanged: !canWrite || saving
                          ? null
                          : (v) => setState(() {
                              selection = selection.copyWith(canCreate: v);
                              preserveInactiveMaximum = false;
                            }),
                    ),
                    _CrudFlag(
                      label: 'Actualizar (U)',
                      value: selection.canUpdate,
                      onChanged: !canWrite || saving
                          ? null
                          : (v) => setState(() {
                              selection = selection.copyWith(canUpdate: v);
                              preserveInactiveMaximum = false;
                            }),
                    ),
                    _CrudFlag(
                      label: 'Eliminar (D)',
                      value: selection.canDelete,
                      onChanged: !canWrite || saving
                          ? null
                          : (v) => setState(() {
                              selection = selection.copyWith(canDelete: v);
                              preserveInactiveMaximum = false;
                            }),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Permiso activo'),
                  value: selection.activo,
                  onChanged: !canWrite || saving
                      ? null
                      : (v) => setState(() {
                          selection = selection.copyWith(activo: v);
                          preserveInactiveMaximum = false;
                        }),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: !canWrite || saving || !canSave ? null : _save,
          icon: const Icon(Icons.save),
          label: const Text('Guardar'),
        ),
      ],
    ),
  );
}
}

class _CrudFlag extends StatelessWidget {
  const _CrudFlag({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) =>
      FilterChip(label: Text(label), selected: value, onSelected: onChanged);
}

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.searchController,
    required this.onApplySearch,
    required this.onClearSearch,
    required this.status,
    required this.onStatusChanged,
  });

  final TextEditingController searchController;
  final VoidCallback onApplySearch;
  final VoidCallback onClearSearch;
  final String status;
  final ValueChanged<String?> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                decoration: const InputDecoration(
                  labelText: 'Buscar por nombre',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => onApplySearch(),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: onApplySearch,
              icon: const Icon(Icons.search),
              label: const Text('Filtrar'),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: onClearSearch,
              icon: const Icon(Icons.refresh),
              label: const Text('Limpiar'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey(status),
          initialValue: status,
          decoration: const InputDecoration(
            labelText: 'Estado',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'TODOS', child: Text('TODOS')),
            DropdownMenuItem(value: 'ACTIVO', child: Text('ACTIVO')),
            DropdownMenuItem(value: 'INACTIVO', child: Text('INACTIVO')),
          ],
          onChanged: onStatusChanged,
        ),
      ],
    );
  }
}

class _GrupoRow extends StatelessWidget {
  const _GrupoRow({
    required this.grupo,
    required this.onEdit,
    required this.onDelete,
    required this.onAssign,
    required this.onCrud,
  });

  final AccessGrupoFront grupo;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAssign;
  final VoidCallback onCrud;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        title: Text(grupo.nombre),
        subtitle: Text(grupo.activo ? 'Activo' : 'Inactivo'),
        trailing: Wrap(
          spacing: 8,
          children: [
            IconButton(onPressed: onAssign, icon: const Icon(Icons.link)),
            IconButton(
              onPressed: onCrud,
              tooltip: 'Configurar permisos CRUD',
              icon: const Icon(Icons.admin_panel_settings_outlined),
            ),
            IconButton(onPressed: canWriteAccess(context) ? onEdit : null, icon: const Icon(Icons.edit)),
            IconButton(
              onPressed: canWriteAccess(context) ? onDelete : null,
              icon: const Icon(Icons.delete, color: Colors.red),
            ),
          ],
        ),
      ),
    );
  }
}

class _GrupoFrontForm {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref, {
    AccessGrupoFront? existing,
  }) async {
    final nombreCtrl = TextEditingController(text: existing?.nombre ?? '');
    var activo = existing?.activo ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Nuevo grupo' : 'Editar grupo'),
        content: StatefulBuilder(
          builder: (ctx, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Activo'),
                value: activo,
                onChanged: (v) => setState(() => activo = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (saved != true || !context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);

    final payload = {'NOMBRE': nombreCtrl.text.trim(), 'ACTIVO': activo};

    try {
      final api = ref.read(accessApiProvider);
      if (existing == null) {
        await api.createFrontGrupo(payload);
      } else {
        await api.updateFrontGrupo(existing.id, payload);
      }
      _invalidateAccess(container);
      if (!context.mounted) return;
      ref.invalidate(frontGruposProvider);
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 409) {
        _invalidateAccess(container);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }
}
