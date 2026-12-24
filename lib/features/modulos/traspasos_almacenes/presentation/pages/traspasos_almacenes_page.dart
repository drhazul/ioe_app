import 'dart:async';
import 'dart:math' show min;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/modulos/taller/colaboradores_taller/colaboradores_taller_api.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';

import '../../domain/traspaso_almacen_models.dart';
import '../../providers/traspasos_almacenes_provider.dart';
import '../dialogs/traspaso_articulo_filtros_bar.dart';
import '../dialogs/traspaso_articulos_picker_dialog.dart';

const _tabWarehouses = ['001', 'T001', '002'];
const _articlePageSize = 25;

class TraspasosAlmacenesPage extends ConsumerStatefulWidget {
  const TraspasosAlmacenesPage({super.key});

  @override
  ConsumerState<TraspasosAlmacenesPage> createState() =>
      _TraspasosAlmacenesPageState();
}

class _TraspasosAlmacenesPageState extends ConsumerState<TraspasosAlmacenesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabsController;
  final _docCtrl = TextEditingController();
  final _usuarioCtrl = TextEditingController();
  final _fechaCtrl = TextEditingController();
  String _estatus = '';
  String _appliedDoc = '';
  String _appliedUsuario = '';
  String _appliedFecha = '';
  String _appliedEstatus = '';
  String _sucursal = '';
  String _appliedSucursal = '';
  int _activeTab = 0;
  bool _hasAppliedFilters = false;
  TraspasoAlmacen? _selectedTraspaso;
  List<TraspasoAlmacenArticulo> _selectedArticles = const [];
  List<TraspasoAlmacenArticulo> _allArticleRows = const [];
  List<TraspasoAlmacenArticulo> _visibleArticles = const [];
  Set<int> _selectedArticleIds = <int>{};
  bool _selectionMode = false;
  int _articlePage = 0;
  Map<String, dynamic>? _appliedArticleFilters;
  bool _loadingArticles = false;

  EffectiveFrontCrudPermission get _permission =>
      ref.read(traspasosAlmacenesCrudPermissionProvider).asData?.value ??
      const EffectiveFrontCrudPermission();

  @override
  void initState() {
    super.initState();
    _tabsController = TabController(length: _tabWarehouses.length, vsync: this);
  }

  @override
  void dispose() {
    _tabsController.dispose();
    _docCtrl.dispose();
    _usuarioCtrl.dispose();
    _fechaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final permissionAsync = ref.watch(traspasosAlmacenesCrudPermissionProvider);
    final permission = permissionAsync.asData?.value;
    if (permissionAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (permission == null) {
      return const Scaffold(
        body: Center(
          child: Text('No se pudieron validar permisos de Traspasos.'),
        ),
      );
    }
    if (!permission.canRead) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Traspasos entre almacenes'),
          actions: [
            IconButton(
              tooltip: permission.canCreate
                  ? 'Para crear también se necesita Lectura para cargar sucursales'
                  : 'Sin permiso de creación',
              onPressed: null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        body: const Center(
          child: Text('No tienes permiso de consulta para Traspasos.'),
        ),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Traspasos entre almacenes'),
          actions: [
            IconButton(
              tooltip: 'Historial',
              icon: const Icon(Icons.history),
              onPressed: permission.canRead ? _showHistory : null,
            ),
            if (permission.canCreate)
              IconButton(
                tooltip: 'Nueva solicitud',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: permission.canRead ? _startNewRequest : null,
              ),
            IconButton(
              tooltip: 'Recargar',
              icon: const Icon(Icons.refresh),
              onPressed: permission.canRead ? _refresh : null,
            ),
          ],
          bottom: TabBar(
            controller: _tabsController,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            onTap: (index) => setState(() {
              _activeTab = index;
              _selectedTraspaso = null;
              _selectedArticles = const [];
              _allArticleRows = const [];
              _visibleArticles = const [];
              _selectedArticleIds = <int>{};
              _selectionMode = false;
              _articlePage = 0;
              _appliedArticleFilters = null;
            }),
            tabs: const [
              Tab(text: 'Traspasos Piso de Venta'),
              Tab(text: 'Traspasos Taller'),
              Tab(text: 'Traspasos Bodega'),
            ],
          ),
        ),
        body: Column(
          children: [
            _filtersBar(),
            Expanded(
              child: TabBarView(
                controller: _tabsController,
                children: List.generate(
                  _tabWarehouses.length,
                  (index) => _buildWorkspace(index),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filtersBar() => Padding(
    padding: const EdgeInsets.all(12),
    child: Align(
      alignment: Alignment.center,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _branchFilter(),
          _textFilter(_docCtrl, 'Documento', 170),
          _textFilter(_usuarioCtrl, 'Usuario', 170),
          SizedBox(
            width: 230,
            child: DropdownButtonFormField<String>(
              initialValue: _estatus,
              isExpanded: true,
              isDense: true,
              decoration: const InputDecoration(
                labelText: 'Estatus',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: '', child: Text('Todos')),
                DropdownMenuItem(value: 'BORRADOR', child: Text('BORRADOR')),
                DropdownMenuItem(value: 'LIBERADO', child: Text('LIBERADO')),
                DropdownMenuItem(value: 'ENVIADO', child: Text('ENVIADO')),
                DropdownMenuItem(
                  value: 'COMPLETADO',
                  child: Text('COMPLETADO'),
                ),
                DropdownMenuItem(value: 'CANCELADO', child: Text('CANCELADO')),
                DropdownMenuItem(value: 'RECHAZADO', child: Text('RECHAZADO')),
              ],
              onChanged: (value) => setState(() => _estatus = value ?? ''),
            ),
          ),
          SizedBox(
            width: 165,
            child: TextField(
              controller: _fechaCtrl,
              readOnly: true,
              decoration: InputDecoration(
                labelText: 'Fecha',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.calendar_month),
                  tooltip: 'Seleccionar fecha',
                  onPressed: _pickDate,
                ),
              ),
              onTap: _pickDate,
            ),
          ),
          FilledButton.icon(
            onPressed: _applyFilters,
            icon: const Icon(Icons.search),
            label: const Text('Aplicar filtros'),
          ),
          OutlinedButton.icon(
            onPressed: _clearFilters,
            icon: const Icon(Icons.clear),
            label: const Text('Limpiar filtros'),
          ),
        ],
      ),
    ),
  );

  Widget _branchFilter() {
    final sucursales = ref.watch(traspasosAlmacenesSucursalesProvider);
    return SizedBox(
      width: 250,
      child: sucursales.when(
        data: (items) {
          final options = [...items]..sort((a, b) => a.suc.compareTo(b.suc));
          final selected = options.where((item) => item.suc == _sucursal);
          final selectedLabel = selected.isEmpty
              ? 'Todas'
              : '${selected.first.suc} - ${selected.first.nombre.isNotEmpty ? selected.first.nombre : selected.first.suc}';
          return PopupMenuButton<String>(
            tooltip: 'Seleccionar sucursal',
            onSelected: (value) => setState(() => _sucursal = value),
            itemBuilder: (context) => [
              const PopupMenuItem(value: '', child: Text('Todas')),
              ...options.map(
                (item) => PopupMenuItem(
                  value: item.suc,
                  child: Text(
                    '${item.suc} - ${item.nombre.isNotEmpty ? item.nombre : item.suc}',
                  ),
                ),
              ),
            ],
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Sucursal',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(selectedLabel, overflow: TextOverflow.ellipsis),
                  ),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          );
        },
        loading: () => const LinearProgressIndicator(),
        error: (error, stack) => const Tooltip(
          message: 'No se pudieron cargar las sucursales.',
          child: Text('Sucursal no disponible'),
        ),
      ),
    );
  }

  Widget _buildWorkspace(int tab) {
    final query = _queryFor(tab);
    final result = _hasAppliedFilters
        ? ref.watch(traspasosAlmacenesProvider(query))
        : null;
    return Row(
      children: [
        SizedBox(width: 360, child: _documentsPane(result)),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(child: _rightPane()),
      ],
    );
  }

  Widget _documentsPane(
    AsyncValue<TraspasoAlmacenPageResult>? result,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Row(
          children: [
            Icon(
              Icons.view_list_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Documentos de traspaso',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      const Divider(height: 1),
      Expanded(
        child: result == null
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Aplica al menos un filtro para ver documentos.'),
                ),
              )
            : result.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const Center(
                  child: Text('No se pudieron cargar los documentos.'),
                ),
                data: (page) => page.items.isEmpty
                    ? const Center(
                        child: Text('Sin documentos para el filtro.'),
                      )
                    : ListView.separated(
                        itemCount: page.items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = page.items[index];
                          final selected = _selectedTraspaso?.doc == item.doc;
                          final colors = Theme.of(context).colorScheme;
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                            child: Material(
                              color: selected
                                  ? colors.primaryContainer
                                  : colors.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(
                                  color: selected
                                      ? colors.primary
                                      : colors.outlineVariant,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _selectDocument(item),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.description_outlined,
                                        size: 19,
                                        color: selected
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text.rich(
                                          TextSpan(
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: selected
                                                  ? colors.onPrimaryContainer
                                                  : colors.onSurfaceVariant,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: _documentNumber(item.doc),
                                                style: TextStyle(
                                                  fontWeight: selected
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: selected
                                                      ? colors
                                                            .onPrimaryContainer
                                                      : colors.onSurface,
                                                ),
                                              ),
                                              if (_documentBranchLabel(
                                                item,
                                              ).isNotEmpty)
                                                TextSpan(
                                                  text:
                                                      ' · ${_documentBranchLabel(item)}',
                                                ),
                                              TextSpan(
                                                text:
                                                    ' · ${item.estatus} · ${_dateLabel(item.fecha)}',
                                              ),
                                            ],
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
      ),
    ],
  );

  Widget _rightPane() {
    final selected = _selectedTraspaso;
    if (selected == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, size: 42, color: Colors.grey),
            SizedBox(height: 12),
            Text('Selecciona un documento para ver el detalle.'),
          ],
        ),
      );
    }
    return _selectedDocumentPane(selected);
  }

  Widget _selectedDocumentPane(TraspasoAlmacen document) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TraspasoHeaderBand(traspaso: document, articles: _selectedArticles),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: _detailStatusActions(document),
              ),
            ),
            _articleNavigator(),
          ],
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 14),
              if (_activeTab != 1) ...[
                TraspasoArticuloFiltrosBar(
                  key: ValueKey('filtros-${document.doc}'),
                  sucursal: document.sucursalSalida,
                  busy: _loadingArticles,
                  onApply: (filters) => _applyArticleFilters(document, filters),
                  onClear: () => _clearArticleFilters(document),
                ),
                const SizedBox(height: 8),
              ],
              Expanded(child: _selectedArticleTable(document)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _selectedArticleTable(TraspasoAlmacen document) {
    if (_loadingArticles) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_selectedArticles.isEmpty && !_selectionMode) {
      return const Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text('Sin artículos capturados.'),
        ),
      );
    }
    if (_visibleArticles.isEmpty) {
      return const Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text('Sin artículos que coincidan con los filtros.'),
        ),
      );
    }
    final canEdit =
        document.estatus.toUpperCase() == 'BORRADOR' &&
        !document.tieneDocumentoFuente &&
        _permission.canUpdate;
    final canDelete =
        document.estatus.toUpperCase() == 'BORRADOR' &&
        !document.tieneDocumentoFuente &&
        _permission.canDelete;
    final selecting =
        _selectionMode &&
        document.tieneDocumentoFuente &&
        _permission.canUpdate;
    final destinationStockLabel =
        'Existencia destino (${document.almacenEntrada})';
    final sourceStockLabel = 'Existencia origen (${document.almacenSalida})';
    final showLaboratorio = document.almacenEntrada == 'T001';
    final pageArticles = _visibleArticles
        .skip(_articlePage * _articlePageSize)
        .take(_articlePageSize);
    return SingleChildScrollView(
      child: Align(
        alignment: Alignment.topLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 32,
            horizontalMargin: 24,
            headingRowHeight: 48,
            dataRowMinHeight: 48,
            dataRowMaxHeight: 48,
            dividerThickness: 1,
            columns: [
              if (selecting)
                DataColumn(
                  label: Checkbox(
                    tristate: true,
                    value: _visibleArticles.isEmpty
                        ? false
                        : _visibleArticles.every(
                            (article) =>
                                _selectedArticleIds.contains(article.id),
                          )
                        ? true
                        : _visibleArticles.any(
                            (article) =>
                                _selectedArticleIds.contains(article.id),
                          )
                        ? null
                        : false,
                    onChanged: _visibleArticles.isEmpty
                        ? null
                        : (value) =>
                              _setAllVisibleArticleSelections(value == true),
                  ),
                ),
              const DataColumn(label: Text('Artículo')),
              const DataColumn(label: Text('Descripción')),
              if (showLaboratorio) const DataColumn(label: Text('LABORATORIO')),
              DataColumn(label: Text(destinationStockLabel), numeric: true),
              DataColumn(label: Text(sourceStockLabel), numeric: true),
              const DataColumn(label: Text('Cantidad'), numeric: true),
              const DataColumn(label: Text('Importe'), numeric: true),
              const DataColumn(label: Text('Total'), numeric: true),
              if (canEdit || canDelete)
                const DataColumn(label: Text('Acciones')),
            ],
            rows: pageArticles
                .map(
                  (article) => DataRow(
                    cells: [
                      if (selecting)
                        DataCell(
                          Checkbox(
                            value: _selectedArticleIds.contains(article.id),
                            onChanged: (value) =>
                                _setArticleSelection(article.id, value == true),
                          ),
                        ),
                      DataCell(Text(article.articulo)),
                      DataCell(
                        SizedBox(width: 360, child: Text(article.descripcion)),
                      ),
                      if (showLaboratorio)
                        DataCell(
                          Text(
                            article.laboratorio.isEmpty
                                ? '—'
                                : article.laboratorio,
                          ),
                        ),
                      DataCell(Text(_decimal(article.existenciaDestino))),
                      DataCell(Text(_decimal(article.existenciaOrigen))),
                      DataCell(Text(_decimal(article.cantidad))),
                      DataCell(Text(_money(article.costo))),
                      DataCell(Text(_money(article.importe))),
                      if (canEdit || canDelete)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (canEdit)
                                IconButton(
                                  tooltip: 'Editar cantidad',
                                  onPressed: _loadingArticles
                                      ? null
                                      : () => _editArticleQuantity(article),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                              if (canDelete)
                                IconButton(
                                  tooltip: 'Eliminar artículo',
                                  onPressed: _loadingArticles
                                      ? null
                                      : () => _removeArticle(article),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _articleNavigator() {
    final total = _visibleArticles.length;
    final pageCount = total == 0
        ? 1
        : (total + _articlePageSize - 1) ~/ _articlePageSize;
    final first = _articlePage == 0;
    final last = _articlePage >= pageCount - 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Artículos en lista: $total'),
        const SizedBox(width: 8),
        IconButton.outlined(
          tooltip: 'Primera página de artículos',
          onPressed: first ? null : () => _setArticlePage(0),
          icon: const Icon(Icons.first_page),
        ),
        IconButton.outlined(
          tooltip: 'Página anterior de artículos',
          onPressed: first ? null : () => _setArticlePage(_articlePage - 1),
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton.outlined(
          tooltip: 'Página siguiente de artículos',
          onPressed: last ? null : () => _setArticlePage(_articlePage + 1),
          icon: const Icon(Icons.chevron_right),
        ),
        IconButton.outlined(
          tooltip: 'Última página de artículos',
          onPressed: last ? null : () => _setArticlePage(pageCount - 1),
          icon: const Icon(Icons.last_page),
        ),
      ],
    );
  }

  void _setArticlePage(int page) {
    final lastPage = _visibleArticles.isEmpty
        ? 0
        : (_visibleArticles.length - 1) ~/ _articlePageSize;
    setState(() => _articlePage = page.clamp(0, lastPage));
  }

  void _setArticleSelection(int id, bool selected) {
    setState(() {
      if (selected) {
        _selectedArticleIds.add(id);
      } else {
        _selectedArticleIds.remove(id);
      }
      _selectedArticles = _allArticleRows
          .where((article) => _selectedArticleIds.contains(article.id))
          .toList();
    });
  }

  void _setAllVisibleArticleSelections(bool selected) {
    setState(() {
      for (final article in _visibleArticles) {
        if (selected) {
          _selectedArticleIds.add(article.id);
        } else {
          _selectedArticleIds.remove(article.id);
        }
      }
      _selectedArticles = _allArticleRows
          .where((article) => _selectedArticleIds.contains(article.id))
          .toList();
    });
  }

  List<Widget> _detailStatusActions(TraspasoAlmacen document) {
    final canCreate = _permission.canCreate;
    final canUpdate = _permission.canUpdate;
    if (!canCreate && !canUpdate) return const [];
    switch (document.estatus.toUpperCase()) {
      case 'BORRADOR':
        if (document.tieneDocumentoFuente) {
          if (_selectionMode) {
            if (!canUpdate) return const [];
            return [
              FilledButton.icon(
                onPressed: _selectedArticleIds.isEmpty || _loadingArticles
                    ? null
                    : () => _confirmArticleSelection(document),
                icon: const Icon(Icons.check),
                label: const Text('Confirmar'),
              ),
              OutlinedButton.icon(
                onPressed: () => _changeSelectedStatus('CANCELADO', 'Cancelar'),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancelar'),
              ),
            ];
          }
          return [
            if (canUpdate)
              FilledButton.icon(
                onPressed: _selectedArticles.isEmpty || _loadingArticles
                    ? null
                    : () => _changeSelectedStatus('LIBERADO', 'Liberar'),
                icon: const Icon(Icons.send_outlined),
                label: const Text('Liberar'),
              ),
            if (canUpdate)
              OutlinedButton.icon(
                onPressed: () => _changeSelectedStatus('CANCELADO', 'Cancelar'),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancelar'),
              ),
            if (canUpdate)
              OutlinedButton.icon(
                onPressed: _loadingArticles
                    ? null
                    : () => _enableArticleSelection(document),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
              ),
          ];
        }
        return [
          if (canCreate)
            FilledButton.icon(
              onPressed: () => _openArticlePicker(document),
              icon: const Icon(Icons.add),
              label: const Text('Agregar artículos'),
            ),
          if (canUpdate)
            FilledButton.icon(
              onPressed: _selectedArticles.isEmpty || _loadingArticles
                  ? null
                  : () => document.almacenEntrada.trim().toUpperCase() == 'T001'
                        ? _releaseToWorkshop(document)
                        : _changeSelectedStatus('LIBERADO', 'Liberar'),
              icon: const Icon(Icons.send_outlined),
              label: const Text('Liberar'),
            ),
          if (canUpdate)
            OutlinedButton.icon(
              onPressed: () => _changeSelectedStatus('CANCELADO', 'Cancelar'),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancelar'),
            ),
        ];
      case 'LIBERADO':
        if (!canUpdate) return const [];
        return [
          FilledButton.icon(
            onPressed: () => _changeSelectedStatus('ENVIADO', 'Enviar'),
            icon: const Icon(Icons.local_shipping_outlined),
            label: const Text('Enviar'),
          ),
          OutlinedButton.icon(
            onPressed: () => _changeSelectedStatus('CANCELADO', 'Cancelar'),
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Cancelar'),
          ),
        ];
      case 'ENVIADO':
        if (!canUpdate) return const [];
        return [
          FilledButton.icon(
            onPressed: _loadingArticles
                ? null
                : () => _changeSelectedStatus('COMPLETADO', 'Contabilizar'),
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('Contabilizar'),
          ),
        ];
      default:
        return const [];
    }
  }

  Future<void> _selectDocument(TraspasoAlmacen document) async {
    if (!_permission.canRead) return;
    setState(() {
      _selectedTraspaso = document;
      _selectedArticles = const [];
      _allArticleRows = const [];
      _visibleArticles = const [];
      _selectedArticleIds = <int>{};
      _selectionMode =
          document.tieneDocumentoFuente && !document.articulosConfirmados;
      _articlePage = 0;
      _appliedArticleFilters = null;
    });
    await _loadSelectedArticles();
  }

  Future<void> _loadSelectedArticles() async {
    if (!_permission.canRead) return;
    final document = _selectedTraspaso;
    if (document == null) return;
    setState(() => _loadingArticles = true);
    try {
      final api = ref.read(traspasosAlmacenesApiProvider);
      final articles = await api.fetchArticles(document.doc);
      final filters = _appliedArticleFilters;
      final visibleArticles = filters == null
          ? articles
          : await api.fetchArticles(document.doc, filters: filters);
      if (mounted && _selectedTraspaso?.doc == document.doc) {
        final selectionMode =
            document.tieneDocumentoFuente && !document.articulosConfirmados;
        final selectedIds = articles
            .where((article) => article.seleccionado)
            .map((article) => article.id)
            .toSet();
        final selectedArticles = articles
            .where((article) => selectedIds.contains(article.id))
            .toList();
        final totalCantidad = selectedArticles.fold<double>(
          0,
          (total, article) => total + article.cantidad,
        );
        final totalImporte = selectedArticles.fold<double>(
          0,
          (total, article) => total + article.importe,
        );
        setState(() {
          _allArticleRows = articles;
          _selectedArticles = selectedArticles;
          _visibleArticles = visibleArticles;
          _selectedArticleIds = selectedIds;
          _selectionMode = selectionMode;
          final lastPage = visibleArticles.isEmpty
              ? 0
              : (visibleArticles.length - 1) ~/ _articlePageSize;
          if (_articlePage > lastPage) _articlePage = lastPage;
          _selectedTraspaso = TraspasoAlmacen(
            doc: document.doc,
            usuario: document.usuario,
            estatus: document.estatus,
            almacenSalida: document.almacenSalida,
            almacenEntrada: document.almacenEntrada,
            cantidad: totalCantidad,
            importe: totalImporte,
            fecha: document.fecha,
            documentoEntradaFuente: document.documentoEntradaFuente,
            documentoSalidaFuente: document.documentoSalidaFuente,
            articulosConfirmados: document.articulosConfirmados,
          );
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron cargar los artículos: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingArticles = false);
    }
  }

  Future<void> _applyArticleFilters(
    TraspasoAlmacen document,
    TraspasoArticuloFiltros filters,
  ) async {
    if (!_permission.canRead) return;
    setState(() => _loadingArticles = true);
    try {
      final visible = await ref
          .read(traspasosAlmacenesApiProvider)
          .fetchArticles(document.doc, filters: filters.toQuery());
      if (!mounted || _selectedTraspaso?.doc != document.doc) return;
      setState(() {
        _appliedArticleFilters = filters.toQuery();
        _visibleArticles = visible;
        _articlePage = 0;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron filtrar los artículos: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingArticles = false);
    }
  }

  Future<void> _confirmArticleSelection(TraspasoAlmacen document) async {
    if (!_permission.canUpdate) return;
    final ids = _selectedArticleIds.toList()..sort();
    if (ids.isEmpty) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar artículos'),
        content: Text(
          '¿Confirmas ${ids.length} artículos con las cantidades registradas? '
          'Solo se incluirán los artículos seleccionados en el traspaso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _loadingArticles = true);
    try {
      final updated = await ref
          .read(traspasosAlmacenesApiProvider)
          .updateArticleSelection(document.doc, confirm: true, articleIds: ids);
      if (!mounted || _selectedTraspaso?.doc != document.doc) return;
      setState(() {
        _selectedTraspaso = updated;
        _selectionMode = false;
        _appliedArticleFilters = null;
        _articlePage = 0;
      });
      await _loadSelectedArticles();
    } catch (error) {
      if (mounted) {
        setState(() => _loadingArticles = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron confirmar los artículos: $error'),
          ),
        );
      }
    }
  }

  Future<void> _enableArticleSelection(TraspasoAlmacen document) async {
    if (!_permission.canUpdate) return;
    setState(() => _loadingArticles = true);
    try {
      final updated = await ref
          .read(traspasosAlmacenesApiProvider)
          .updateArticleSelection(document.doc, confirm: false);
      if (!mounted || _selectedTraspaso?.doc != document.doc) return;
      setState(() {
        _selectedTraspaso = updated;
        _selectionMode = true;
        _articlePage = 0;
      });
      await _loadSelectedArticles();
    } catch (error) {
      if (mounted) {
        setState(() => _loadingArticles = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo editar la selección: $error')),
        );
      }
    }
  }

  Future<void> _clearArticleFilters(TraspasoAlmacen document) async {
    if (!_permission.canRead) return;
    setState(() => _loadingArticles = true);
    try {
      final articles = await ref
          .read(traspasosAlmacenesApiProvider)
          .fetchArticles(document.doc);
      if (!mounted || _selectedTraspaso?.doc != document.doc) return;
      setState(() {
        _appliedArticleFilters = null;
        _visibleArticles = articles;
        _articlePage = 0;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudieron limpiar los filtros: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingArticles = false);
    }
  }

  Future<bool> _addPickedArticles(
    TraspasoAlmacen document,
    List<TraspasoArticuloSeleccionado> selected,
  ) async {
    if (!_permission.canCreate || selected.isEmpty || !mounted) return false;
    setState(() => _loadingArticles = true);
    try {
      await ref
          .read(traspasosAlmacenesApiProvider)
          .addArticles(
            document.doc,
            selected
                .map(
                  (item) => {
                    'art': item.articulo.art,
                    'descripcion': item.articulo.des ?? '',
                    'cantidad': item.cantidad,
                  },
                )
                .toList(),
          );
      await _loadSelectedArticles();
      if (_hasAppliedFilters) {
        ref.invalidate(traspasosAlmacenesProvider(_queryFor(_activeTab)));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${selected.length} artículo(s) agregado(s) al documento ${_documentNumber(document.doc)}.',
            ),
          ),
        );
      }
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron agregar los artículos: $error'),
          ),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _loadingArticles = false);
    }
  }

  Future<void> _openArticlePicker(TraspasoAlmacen document) async {
    if (!_permission.canCreate || !_permission.canRead) return;
    final screen = MediaQuery.sizeOf(context);
    final width = screen.width < 808 ? screen.width - 48 : 760.0;
    final height = screen.height < 738 ? screen.height - 48 : 690.0;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: width,
          height: height,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TraspasoArticulosPickerDialog(
              sucursal: document.sucursalSalida,
              soloInsumosTaller: document.almacenEntrada == 'T001',
              onAdd: (selected) async {
                final added = await _addPickedArticles(document, selected);
                if (added && dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              onCancel: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editArticleQuantity(TraspasoAlmacenArticulo article) async {
    if (!_permission.canUpdate) return;
    final document = _selectedTraspaso;
    if (document == null) return;
    final controller = TextEditingController(text: _decimal(article.cantidad));
    final quantity = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Cantidad ${article.articulo}'),
        content: SizedBox(
          width: 280,
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Cantidad',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) {
              final value = double.tryParse(
                controller.text.trim().replaceAll(',', '.'),
              );
              if (value != null && value > 0) {
                Navigator.of(dialogContext).pop(value);
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(
                controller.text.trim().replaceAll(',', '.'),
              );
              if (value != null && value > 0) {
                Navigator.of(dialogContext).pop(value);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (quantity == null || !mounted) return;
    setState(() => _loadingArticles = true);
    try {
      await ref
          .read(traspasosAlmacenesApiProvider)
          .updateArticleQuantity(document.doc, article.id, quantity);
      await _loadSelectedArticles();
      if (_hasAppliedFilters) {
        ref.invalidate(traspasosAlmacenesProvider(_queryFor(_activeTab)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar la cantidad: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingArticles = false);
    }
  }

  Future<void> _removeArticle(TraspasoAlmacenArticulo article) async {
    if (!_permission.canDelete) return;
    final document = _selectedTraspaso;
    if (document == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar artículo'),
        content: Text('¿Deseas eliminar ${article.articulo} del traspaso?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loadingArticles = true);
    try {
      await ref
          .read(traspasosAlmacenesApiProvider)
          .removeArticle(document.doc, article.id);
      await _loadSelectedArticles();
      if (_hasAppliedFilters) {
        ref.invalidate(traspasosAlmacenesProvider(_queryFor(_activeTab)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo eliminar el artículo: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingArticles = false);
    }
  }

  Future<void> _releaseToWorkshop(TraspasoAlmacen document) async {
    if (!_permission.canUpdate) return;
    try {
      final destinationBranch = document.sucursalEntrada.trim().toUpperCase();
      if (destinationBranch.isEmpty || destinationBranch == '000') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('El traspaso no tiene sucursal destino válida.'),
          ),
        );
        return;
      }
      final result = await ColaboradoresTallerApi(
        ref.read(dioProvider),
      ).listar(frontCode: 'DAT_JAA_TRAS', sucursal: destinationBranch);
      final collaborators = result.items
          .where((person) {
            final department = person.departamento.trim().toUpperCase();
            return person.estatus.trim().toUpperCase() == 'ACTIVO' &&
                person.suc.trim().toUpperCase() == destinationBranch &&
                (department == 'TALLER' || department == 'BISELADO');
          })
          .toList(growable: false);
      if (!mounted) return;
      if (collaborators.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No hay colaboradores activos de Taller disponibles.',
            ),
          ),
        );
        return;
      }

      final selected = await showDialog<ColaboradorTaller>(
        context: context,
        builder: (dialogContext) {
          String? selectedId;
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('¿Quién recibirá el traspaso?'),
              content: SizedBox(
                width: 360,
                height: 180,
                child: ListView.separated(
                  itemCount: collaborators.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final person = collaborators[index];
                    final fullName = [
                      person.nombre,
                      person.apellidos,
                    ].where((part) => part.trim().isNotEmpty).join(' ');
                    final id = person.idopv.trim();
                    final isSelected = selectedId == id;
                    return ListTile(
                      selected: isSelected,
                      onTap: () => setDialogState(() => selectedId = id),
                      leading: Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      title: Text(fullName.isEmpty ? id : fullName),
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: EdgeInsets.zero,
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: selectedId == null
                      ? null
                      : () => Navigator.pop(
                          dialogContext,
                          collaborators.firstWhere(
                            (person) => person.idopv.trim() == selectedId,
                          ),
                        ),
                  child: const Text('Continuar'),
                ),
              ],
            ),
          );
        },
      );
      if (selected == null || !mounted) return;
      final receiverName = [
        selected.nombre,
        selected.apellidos,
      ].where((part) => part.trim().isNotEmpty).join(' ');
      await _changeSelectedStatus(
        'LIBERADO',
        'Liberar',
        usrR: selected.idopv,
        receiverName: receiverName.isEmpty ? selected.idopv : receiverName,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron cargar los colaboradores: $error'),
          ),
        );
      }
    }
  }

  Future<void> _changeSelectedStatus(
    String status,
    String label, {
    String? usrR,
    String? receiverName,
  }) async {
    if (!_permission.canUpdate) return;
    final document = _selectedTraspaso;
    if (document == null) return;
    if (status == 'LIBERADO') {
      final shortages = _selectedArticles
          .where((article) => article.cantidad > article.existenciaOrigen)
          .toList();
      if (shortages.isNotEmpty) {
        await _showInsufficientStockAlert(shortages);
        return;
      }
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          status == 'LIBERADO'
              ? 'Confirmar liberación'
              : status == 'COMPLETADO'
              ? 'Confirmar contabilización'
              : '$label traspaso',
        ),
        content: Text(
          status == 'LIBERADO'
              ? '¿Confirmas liberar el documento ${_documentNumber(document.doc)} con ${_selectedArticles.length} artículos?${receiverName == null ? '' : '\n\nRecibe: $receiverName'}'
              : status == 'COMPLETADO'
              ? '¿Confirmas contabilizar el documento ${_documentNumber(document.doc)} y cambiarlo a COMPLETADO?'
              : '¿Deseas $label el documento ${_documentNumber(document.doc)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final updated = await ref
          .read(traspasosAlmacenesApiProvider)
          .updateStatus(document.doc, status, usrR: usrR);
      if (!mounted) return;
      setState(() {
        _selectedTraspaso = updated;
      });
      if (_hasAppliedFilters) {
        ref.invalidate(traspasosAlmacenesProvider(_queryFor(_activeTab)));
      }
    } catch (error) {
      final message = _apiErrorMessage(error);
      if (status == 'LIBERADO' &&
          message.toLowerCase().contains('existencia insuficiente')) {
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Existencia insuficiente'),
              content: Text(message),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Entendido'),
                ),
              ],
            ),
          );
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar el estatus: $error')),
        );
      }
    }
  }

  Future<void> _showInsufficientStockAlert(
    List<TraspasoAlmacenArticulo> shortages,
  ) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Existencia insuficiente'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No se puede liberar: la cantidad solicitada supera la existencia del almacén de origen.',
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final article in shortages)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${article.articulo} — existencia ${_decimal(article.existenciaOrigen)}, solicitada ${_decimal(article.cantidad)}',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Ajusta la cantidad o verifica el stock antes de liberar.',
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );

  TraspasosAlmacenesQuery _queryFor(int tab) => TraspasosAlmacenesQuery(
    tipo: _tabWarehouses[tab],
    page: 1,
    limit: 200,
    doc: _appliedDoc,
    usuario: _appliedUsuario,
    estatus: _appliedEstatus,
    fecha: _appliedFecha,
    sucursal: _appliedSucursal,
  );

  Widget _textFilter(
    TextEditingController controller,
    String label,
    double width,
  ) => SizedBox(
    width: width,
    child: TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onSubmitted: (_) => _applyFilters(),
    ),
  );

  void _applyFilters() {
    final hasCriteria =
        _docCtrl.text.trim().isNotEmpty ||
        _usuarioCtrl.text.trim().isNotEmpty ||
        _fechaCtrl.text.trim().isNotEmpty ||
        _estatus.isNotEmpty ||
        _sucursal.isNotEmpty;
    setState(() {
      _selectedTraspaso = null;
      _selectedArticles = const [];
      _allArticleRows = const [];
      _visibleArticles = const [];
      _selectedArticleIds = <int>{};
      _selectionMode = false;
      _articlePage = 0;
      _appliedArticleFilters = null;
      _appliedDoc = _docCtrl.text.trim();
      _appliedUsuario = _usuarioCtrl.text.trim();
      _appliedFecha = _fechaCtrl.text.trim();
      _appliedEstatus = _estatus;
      _appliedSucursal = _sucursal;
      _hasAppliedFilters = hasCriteria;
    });
  }

  void _clearFilters() {
    _docCtrl.clear();
    _usuarioCtrl.clear();
    _fechaCtrl.clear();
    setState(() {
      _selectedTraspaso = null;
      _selectedArticles = const [];
      _allArticleRows = const [];
      _visibleArticles = const [];
      _selectedArticleIds = <int>{};
      _selectionMode = false;
      _articlePage = 0;
      _appliedArticleFilters = null;
      _estatus = '';
      _sucursal = '';
      _appliedDoc = '';
      _appliedUsuario = '';
      _appliedFecha = '';
      _appliedEstatus = '';
      _appliedSucursal = '';
      _hasAppliedFilters = false;
    });
  }

  void _refresh() {
    if (!_permission.canRead) return;
    if (_hasAppliedFilters) {
      ref.invalidate(traspasosAlmacenesProvider(_queryFor(_activeTab)));
    }
    if (_selectedTraspaso != null) _loadSelectedArticles();
  }

  Future<void> _showHistory() async {
    if (!_permission.canRead) return;
    await showDialog<void>(
      context: context,
      builder: (context) => _TraspasoHistoryDialog(
        fetchPage: (page) => ref
            .read(traspasosAlmacenesApiProvider)
            .fetchHistory(page: page, limit: 100),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_fechaCtrl.text) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      _fechaCtrl.text =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _startNewRequest() async {
    if (!_permission.canCreate || !_permission.canRead) return;
    final created = await showDialog<TraspasoAlmacen>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _NewTraspasoAlmacenDialog(),
    );
    if (created == null || !mounted) return;
    final destinationTab = _tabWarehouses.indexOf(created.almacenEntrada);
    if (destinationTab >= 0) {
      _tabsController.animateTo(destinationTab);
    }
    final visibleDocumentNumber = _documentNumber(created.doc);
    _docCtrl.text = visibleDocumentNumber;
    _usuarioCtrl.clear();
    _fechaCtrl.clear();
    setState(() {
      _activeTab = destinationTab >= 0 ? destinationTab : _activeTab;
      _selectedTraspaso = created;
      _selectedArticles = const [];
      _allArticleRows = const [];
      _visibleArticles = const [];
      _selectedArticleIds = <int>{};
      _selectionMode =
          created.tieneDocumentoFuente && !created.articulosConfirmados;
      _articlePage = 0;
      _appliedArticleFilters = null;
      _estatus = '';
      _sucursal = created.sucursalSalida;
      _appliedDoc = created.doc;
      _appliedUsuario = '';
      _appliedFecha = '';
      _appliedEstatus = '';
      _appliedSucursal = created.sucursalSalida;
      _hasAppliedFilters = true;
    });
    await _loadSelectedArticles();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Solicitud ${_documentNumber(created.doc)} creada en BORRADOR.',
          ),
        ),
      );
    }
  }
}

class _NewTraspasoAlmacenDialog extends ConsumerStatefulWidget {
  const _NewTraspasoAlmacenDialog();

  @override
  ConsumerState<_NewTraspasoAlmacenDialog> createState() =>
      _NewTraspasoAlmacenDialogState();
}

class _NewTraspasoAlmacenDialogState
    extends ConsumerState<_NewTraspasoAlmacenDialog> {
  final _sourceDocCtrl = TextEditingController();
  Timer? _sourceLookupDebounce;
  String? _almacenOrigen;
  String? _almacenDestino;
  String? _sucursalOrigen;
  String? _sucursalDestino;
  bool _saving = false;
  bool _loadingSource = false;
  String? _sourceError;
  String? _loadedSourceDoc;
  List<TraspasoArticuloFuente> _sourceArticles = const [];

  @override
  void dispose() {
    _sourceLookupDebounce?.cancel();
    _sourceDocCtrl.dispose();
    super.dispose();
  }

  bool get _supportsSourceDocument =>
      (_almacenOrigen == '002' && _almacenDestino == '001') ||
      (_almacenOrigen == '001' && _almacenDestino == '002');

  String get _sourceDocumentLabel =>
      _almacenOrigen == '002' && _almacenDestino == '001'
      ? 'Documento de recepción'
      : 'Documento del traspaso de Piso de Venta';

  bool get _canCreate =>
      !_saving &&
      !_loadingSource &&
      _almacenOrigen != null &&
      _almacenDestino != null &&
      _sucursalOrigen != null &&
      _sucursalDestino != null &&
      _almacenOrigen != _almacenDestino &&
      (!_supportsSourceDocument ||
          _sourceDocCtrl.text.trim().isEmpty ||
          (_sourceArticles.isNotEmpty &&
              _loadedSourceDoc == _sourceDocCtrl.text.trim()));

  @override
  Widget build(BuildContext context) {
    final sucursales = ref.watch(traspasosAlmacenesSucursalesProvider);
    return AlertDialog(
      title: const Text('Nueva solicitud de traspaso'),
      content: SizedBox(
        width: 760,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _warehouseSection(
                      title: 'Origen',
                      warehouseValue: _almacenOrigen,
                      warehouseOptions: const [
                        ('001', 'PISO DE VENTA'),
                        ('002', 'BODEGA'),
                      ],
                      branchValue: _sucursalOrigen,
                      sucursales: sucursales,
                      onWarehouseChanged: (value) =>
                          _warehouseChanged(origin: value),
                      onBranchChanged: (value) => _branchChanged(origin: value),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _warehouseSection(
                      title: 'Destino',
                      warehouseValue: _almacenDestino,
                      warehouseOptions: const [
                        ('001', 'PISO DE VENTA'),
                        ('002', 'BODEGA'),
                        ('T001', 'TALLER'),
                      ],
                      branchValue: _sucursalDestino,
                      sucursales: sucursales,
                      onWarehouseChanged: (value) =>
                          _warehouseChanged(destination: value),
                      onBranchChanged: (value) =>
                          _branchChanged(destination: value),
                    ),
                  ),
                ],
              ),
              if (_almacenOrigen != null && _almacenOrigen == _almacenDestino)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Los almacenes de salida y entrada deben ser distintos.',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              if (_supportsSourceDocument) ...[
                const SizedBox(height: 18),
                Text('$_sourceDocumentLabel (opcional)'),
                const SizedBox(height: 6),
                TextField(
                  controller: _sourceDocCtrl,
                  enabled: !_saving && !_loadingSource,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: 'Número de documento',
                    errorText: _sourceError,
                    suffixIcon: _loadingSource
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                  ),
                  onChanged: _onSourceDocumentChanged,
                  onSubmitted: (_) {
                    _sourceLookupDebounce?.cancel();
                    _lookupSourceDocument();
                  },
                ),
                if (_sourceArticles.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Artículos encontrados: ${_sourceArticles.length}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _canCreate ? _create : null,
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add),
          label: const Text('Crear'),
        ),
      ],
    );
  }

  Widget _warehouseSection({
    required String title,
    required String? warehouseValue,
    required List<(String, String)> warehouseOptions,
    required String? branchValue,
    required AsyncValue<List<TraspasoAlmacenSucursal>> sucursales,
    required ValueChanged<String?> onWarehouseChanged,
    required ValueChanged<String?> onBranchChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      const Text('Almacén'),
      const SizedBox(height: 6),
      _warehouseDropdown(
        value: warehouseValue,
        options: warehouseOptions,
        onChanged: onWarehouseChanged,
      ),
      const SizedBox(height: 14),
      const Text('Sucursal'),
      const SizedBox(height: 6),
      _branchDropdown(
        value: branchValue,
        sucursales: sucursales,
        onChanged: onBranchChanged,
      ),
    ],
  );

  Widget _branchDropdown({
    required String? value,
    required AsyncValue<List<TraspasoAlmacenSucursal>> sucursales,
    required ValueChanged<String?> onChanged,
  }) => sucursales.when(
    data: (items) {
      final options = [...items]..sort((a, b) => a.suc.compareTo(b.suc));
      return DropdownButtonFormField<String>(
        initialValue: options.any((item) => item.suc == value) ? value : null,
        isExpanded: true,
        decoration: const InputDecoration(border: OutlineInputBorder()),
        hint: const Text('Selecciona sucursal'),
        items: options
            .map(
              (item) => DropdownMenuItem(
                value: item.suc,
                child: Text(
                  '${item.suc} - ${item.nombre.isNotEmpty ? item.nombre : item.suc}',
                ),
              ),
            )
            .toList(),
        onChanged: _saving ? null : onChanged,
      );
    },
    loading: () => const LinearProgressIndicator(),
    error: (error, stack) =>
        const Text('No se pudieron cargar las sucursales.'),
  );

  Widget _warehouseDropdown({
    required String? value,
    required List<(String, String)> options,
    required ValueChanged<String?> onChanged,
  }) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(border: OutlineInputBorder()),
    items: options
        .map(
          (option) => DropdownMenuItem(
            value: option.$1,
            child: Text('${option.$1} - ${option.$2}'),
          ),
        )
        .toList(),
    onChanged: _saving ? null : onChanged,
  );

  void _warehouseChanged({String? origin, String? destination}) {
    _sourceLookupDebounce?.cancel();
    setState(() {
      if (origin != null) _almacenOrigen = origin;
      if (destination != null) _almacenDestino = destination;
      _sourceDocCtrl.clear();
      _sourceError = null;
      _loadedSourceDoc = null;
      _sourceArticles = const [];
    });
  }

  void _branchChanged({String? origin, String? destination}) {
    _sourceLookupDebounce?.cancel();
    setState(() {
      if (origin != null) _sucursalOrigen = origin;
      if (destination != null) _sucursalDestino = destination;
      _sourceError = null;
      _loadedSourceDoc = null;
      _sourceArticles = const [];
    });
    if (_sourceDocCtrl.text.trim().isNotEmpty && _supportsSourceDocument) {
      _sourceLookupDebounce = Timer(
        const Duration(milliseconds: 100),
        _lookupSourceDocument,
      );
    }
  }

  void _onSourceDocumentChanged(String value) {
    _sourceLookupDebounce?.cancel();
    setState(() {
      _sourceError = null;
      _loadedSourceDoc = null;
      _sourceArticles = const [];
    });
    if (value.trim().isEmpty ||
        _almacenOrigen == null ||
        _almacenDestino == null) {
      return;
    }
    _sourceLookupDebounce = Timer(
      const Duration(milliseconds: 500),
      _lookupSourceDocument,
    );
  }

  Future<void> _lookupSourceDocument() async {
    final permission = ref
        .read(traspasosAlmacenesCrudPermissionProvider)
        .asData
        ?.value;
    if (permission?.canRead != true) return;
    final doc = _sourceDocCtrl.text.trim();
    if (doc.isEmpty || _almacenOrigen == null || _almacenDestino == null) {
      return;
    }
    setState(() {
      _loadingSource = true;
      _sourceError = null;
      _loadedSourceDoc = null;
      _sourceArticles = const [];
    });
    try {
      final articles = await ref
          .read(traspasosAlmacenesApiProvider)
          .fetchSourceArticles(
            documento: doc,
            almacenSalida: _almacenOrigen!,
            almacenEntrada: _almacenDestino!,
            sucursalSalida: _sucursalOrigen ?? '',
          );
      if (mounted) {
        setState(() {
          _sourceArticles = articles;
          _loadedSourceDoc = doc;
          if (articles.isEmpty) {
            _sourceError = 'El documento no tiene artículos.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _sourceError =
              'No se encontró el documento o no contiene artículos disponibles.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSource = false);
    }
  }

  Future<void> _create() async {
    final permission = ref
        .read(traspasosAlmacenesCrudPermissionProvider)
        .asData
        ?.value;
    if (permission?.canCreate != true || permission?.canRead != true) return;
    if (!_canCreate) return;
    setState(() => _saving = true);
    try {
      final created = await ref
          .read(traspasosAlmacenesApiProvider)
          .create(
            almacenSalida: _almacenOrigen!,
            almacenEntrada: _almacenDestino!,
            sucursalSalida: _sucursalOrigen!,
            sucursalEntrada: _sucursalDestino!,
            documentoFuente:
                _supportsSourceDocument &&
                    _sourceArticles.isNotEmpty &&
                    _loadedSourceDoc == _sourceDocCtrl.text.trim()
                ? _sourceDocCtrl.text.trim()
                : null,
          );
      if (mounted) Navigator.pop(context, created);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo crear la solicitud: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _TraspasoHeaderBand extends StatelessWidget {
  const _TraspasoHeaderBand({required this.traspaso, required this.articles});

  final TraspasoAlmacen traspaso;
  final List<TraspasoAlmacenArticulo> articles;

  @override
  Widget build(BuildContext context) {
    final quantity = articles.fold<double>(
      0,
      (sum, article) => sum + article.cantidad,
    );
    final amount = articles.fold<double>(
      0,
      (sum, article) => sum + article.importe,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            Text(
              'DOC: ${_documentNumber(traspaso.doc)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text('Estatus: ${traspaso.estatus}'),
            Text(
              'Origen: ${_warehouseLabel(traspaso.almacenSalida)}'
              '${traspaso.sucursalSalida.isEmpty ? '' : ' · ${traspaso.sucursalSalida}'}',
            ),
            Text(
              'Destino: ${_warehouseLabel(traspaso.almacenEntrada)}'
              '${traspaso.sucursalEntrada.isEmpty ? '' : ' · ${traspaso.sucursalEntrada}'}',
            ),
            Text('Cantidad: ${_decimal(quantity)}'),
            Text('Importe: ${_money(amount)}'),
          ],
        ),
      ),
    );
  }
}

String _apiErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] != null) {
      final message = data['message'];
      return message is List ? message.join('\n') : message.toString();
    }
  }
  return error.toString();
}

String _documentBranchLabel(TraspasoAlmacen document) {
  final origin = document.sucursalSalida.trim().toUpperCase();
  final destination = document.sucursalEntrada.trim().toUpperCase();
  if (origin.isEmpty) return destination;
  if (destination.isEmpty || destination == origin) return origin;
  return '$origin → $destination';
}

String _warehouseLabel(String code) => switch (code) {
  '001' => '001 - PISO DE VENTA',
  '002' => '002 - BODEGA',
  'T001' => 'T001 - TALLER',
  _ => code,
};

String _documentNumber(String value) => value.trim().replaceFirst(
  RegExp(r'^TA-(?=\d+$)', caseSensitive: false),
  '',
);

String _dateLabel(DateTime? value) => value == null
    ? '—'
    : '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

String _decimal(double value) => value
    .toStringAsFixed(3)
    .replaceFirst(RegExp(r'0+$'), '')
    .replaceFirst(RegExp(r'\.$'), '');

String _money(double value) => '\$${value.toStringAsFixed(2)}';

Widget _historyCell(
  String value, {
  bool isHeader = false,
  bool softWrap = false,
}) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
  child: Text(
    value,
    softWrap: softWrap,
    style: isHeader ? const TextStyle(fontWeight: FontWeight.w600) : null,
  ),
);

class _TraspasoHistoryDialog extends StatefulWidget {
  const _TraspasoHistoryDialog({required this.fetchPage});

  final Future<TraspasoHistorialPageResult> Function(int page) fetchPage;

  @override
  State<_TraspasoHistoryDialog> createState() => _TraspasoHistoryDialogState();
}

class _TraspasoHistoryDialogState extends State<_TraspasoHistoryDialog> {
  static const _pageSize = 100;
  int _page = 1;
  late Future<TraspasoHistorialPageResult> _result;

  @override
  void initState() {
    super.initState();
    _result = widget.fetchPage(_page);
  }

  void _changePage(int page) {
    setState(() {
      _page = page;
      _result = widget.fetchPage(page);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      child: SizedBox(
        width: size.width < 760 ? size.width - 32 : 900,
        height: size.height < 620 ? size.height - 32 : 560,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Historial de traspasos',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<TraspasoHistorialPageResult>(
                  future: _result,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'No se pudo cargar el historial: ${snapshot.error}',
                        ),
                      );
                    }
                    final result = snapshot.data;
                    if (result == null || result.items.isEmpty) {
                      return const Center(
                        child: Text('Sin movimientos registrados.'),
                      );
                    }
                    return Scrollbar(
                      child: SingleChildScrollView(
                        child: LayoutBuilder(
                          builder: (context, _) => Table(
                            columnWidths: const {
                              0: FixedColumnWidth(48),
                              1: FixedColumnWidth(140),
                              2: FixedColumnWidth(205),
                              3: FlexColumnWidth(),
                            },
                            border: TableBorder(
                              horizontalInside: BorderSide(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                            defaultVerticalAlignment:
                                TableCellVerticalAlignment.middle,
                            children: [
                              TableRow(
                                children: [
                                  _historyCell('ID', isHeader: true),
                                  _historyCell('Fecha', isHeader: true),
                                  _historyCell('Almacén', isHeader: true),
                                  _historyCell('Descripción', isHeader: true),
                                ],
                              ),
                              ...result.items.map(
                                (item) => TableRow(
                                  children: [
                                    _historyCell('${item.id}'),
                                    _historyCell(_dateTimeLabel(item.fecha)),
                                    _historyCell(item.almacen),
                                    Tooltip(
                                      message: item.descripcion,
                                      child: _historyCell(
                                        item.descripcion,
                                        softWrap: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 20),
              FutureBuilder<TraspasoHistorialPageResult>(
                future: _result,
                builder: (context, snapshot) {
                  final total = snapshot.data?.total ?? 0;
                  final first = total == 0 ? 0 : ((_page - 1) * _pageSize) + 1;
                  final last = min(_page * _pageSize, total);
                  return Row(
                    children: [
                      Expanded(
                        child: Text('Movimientos $first–$last de $total'),
                      ),
                      IconButton(
                        tooltip: 'Página anterior',
                        onPressed: _page > 1
                            ? () => _changePage(_page - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip: 'Página siguiente',
                        onPressed: _page * _pageSize < total
                            ? () => _changePage(_page + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cerrar'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _dateTimeLabel(DateTime? value) => value == null
    ? '—'
    : '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} '
          '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
