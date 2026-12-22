import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:ioe_app/core/excel_exporter.dart';
import 'package:printing/printing.dart';

import 'ventas_models.dart';
import 'ventas_formatters.dart';
import 'ventas_providers.dart';
import 'ventas_skeleton.dart';
import 'ventas_local_filter_panel.dart';

class VentasProductosClientesPage extends ConsumerStatefulWidget {
  const VentasProductosClientesPage({super.key});

  @override
  ConsumerState<VentasProductosClientesPage> createState() =>
      _VentasProductosClientesPageState();
}

class _VentasProductosClientesPageState
    extends ConsumerState<VentasProductosClientesPage> {
  late VentasFiltros _filtros;
  String _clienteText = '';
  String _productoText = '';
  final _horizontalController = ScrollController();
  final _verticalController = ScrollController();
  final _matrizBusquedaController = TextEditingController();

  List<VentasClienteOpcion> _clienteOptions = const [];
  List<VentasProductoOpcion> _productoOptions = const [];
  VentasClienteOpcion? _selectedCliente;
  VentasProductoOpcion? _selectedProducto;
  int _clienteSearchRequest = 0;
  int _productoSearchRequest = 0;
  String _modo = 'productos';
  String _vista = 'monto';
  String _periodoDesde = '';
  String _periodoHasta = '';
  Set<int> _mesesIncluidos = {for (var i = 1; i <= 12; i++) i};
  bool _exportando = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _filtros = VentasFiltros(
      desde: DateTime(now.year, 1, 1),
      hasta: DateTime(now.year, now.month, now.day),
    );
  }

  @override
  void dispose() {
    _horizontalController.dispose();
    _verticalController.dispose();
    _matrizBusquedaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = _modo == 'productos'
        ? ref
              .watch(ventasProductosProvider(_filtros))
              .when(
                loading: () => const VentasSkeleton(matriz: true),
                error: _error,
                data: _buildProductos,
              )
        : _filtros.productoId.isEmpty
        ? _selectionRequired()
        : ref
              .watch(ventasMatrizProvider(_filtros))
              .when(
                loading: () => const VentasSkeleton(matriz: true),
                error: _error,
                data: _buildClientes,
              );
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/modulos/ventas'),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Análisis de ventas: Productos y Clientes'),
      ),
      body: Container(color: const Color(0xfff4f7fb), child: body),
    );
  }

  Widget _error(Object error, StackTrace stack) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text('No se pudo consultar la matriz: $error'),
    ),
  );

  Widget _selectionRequired() => _page(
    _filters(const []),
    [
      _summary('Clientes', '—'),
      _summary('Venta del producto', '—'),
      _summary('Unidades', '—'),
    ],
    Card(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(
          children: const [
            Icon(Icons.search, size: 42, color: Color(0xff6f8eac)),
            SizedBox(height: 10),
            Text(
              'Selecciona un producto para iniciar la consulta',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 6),
            Text(
              'Escribe en el buscador y elige una coincidencia exacta de la lista.',
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildProductos(VentasMatrizProductos matriz) {
    final visible = _filtrarProductos(matriz);
    final total = visible.filas.fold<double>(
      0,
      (sum, row) => sum + row.totalVenta,
    );
    final units = visible.filas.fold<double>(
      0,
      (sum, row) => sum + row.totalUnidades,
    );
    return _page(
      _filters(matriz.filas.map((row) => row.suc ?? '').toList()),
      [
        _summary('Productos', '${visible.filas.length}'),
        _summary('Venta neta', _money(total)),
        _summary('Unidades', formatVentasNumber(units)),
        _summary(
          'Líder',
          visible.filas.isEmpty
              ? 'Sin resultados'
              : visible.filas.first.producto,
        ),
      ],
      _productMatrix(visible),
      localFilter: _localFilter(
        visible.filas.length,
        matriz.filas.length,
        'Buscar producto, artículo o sucursal',
      ),
    );
  }

  Widget _buildClientes(VentasMatriz matriz) {
    final visible = _filtrarClientes(matriz);
    final total = visible.filas.fold<double>(0, (sum, row) => sum + row.total);
    final units = visible.filas.fold<double>(
      0,
      (sum, row) => sum + row.totalUnidades,
    );
    return _page(
      _filters(matriz.filas.map((row) => row.suc ?? '').toList()),
      [
        _summary('Clientes', '${visible.filas.length}'),
        _summary('Venta del producto', _money(total)),
        _summary('Unidades', formatVentasNumber(units)),
        _summary(
          'Cliente líder',
          visible.filas.isEmpty
              ? 'Sin resultados'
              : visible.filas.first.cliente,
        ),
      ],
      Column(
        children: [
          _topClientesChart(visible),
          const SizedBox(height: 14),
          _clientMatrix(visible),
        ],
      ),
      localFilter: _localFilter(
        visible.filas.length,
        matriz.filas.length,
        'Buscar cliente, ID o sucursal',
      ),
    );
  }

  Widget _page(
    Widget filters,
    List<Widget> summaries,
    Widget matrix, {
    Widget? localFilter,
  }) {
    return RefreshIndicator(
      onRefresh: () async {
        if (_modo == 'productos') {
          ref.invalidate(ventasProductosProvider(_filtros));
          await ref.read(ventasProductosProvider(_filtros).future);
        } else {
          ref.invalidate(ventasMatrizProvider(_filtros));
          await ref.read(ventasMatrizProvider(_filtros).future);
        }
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          filters,
          const SizedBox(height: 14),
          if (localFilter != null) ...[localFilter, const SizedBox(height: 14)],
          Text(
            _modo == 'productos'
                ? 'Productos más vendidos'
                : 'Clientes por producto',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: summaries),
          const SizedBox(height: 14),
          Text(
            _modo == 'productos' ? 'Matriz de productos' : 'Matriz de clientes',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          matrix,
        ],
      ),
    );
  }

  Widget _localFilter(int visible, int total, String label) =>
      VentasLocalFilterPanel(
        title: 'Filtrar resultados',
        description: 'Busca en la matriz actual sin volver a consultar.',
        visible: visible,
        total: total,
        searchController: _matrizBusquedaController,
        searchLabel: label,
        onSearch: (_) => setState(() {}),
        onClear: () {
          _matrizBusquedaController.clear();
          setState(() {});
        },
      );

  VentasMatrizProductos _filtrarProductos(VentasMatrizProductos matriz) {
    final query = _matrizBusquedaController.text.trim().toLowerCase();
    if (query.isEmpty) return matriz;
    return VentasMatrizProductos(
      columnas: matriz.columnas,
      filas: matriz.filas
          .where(
            (row) =>
                row.producto.toLowerCase().contains(query) ||
                (row.art?.toLowerCase().contains(query) ?? false) ||
                (row.upc?.toLowerCase().contains(query) ?? false) ||
                (row.suc?.toLowerCase().contains(query) ?? false),
          )
          .toList(growable: false),
    );
  }

  VentasMatriz _filtrarClientes(VentasMatriz matriz) {
    final query = _matrizBusquedaController.text.trim().toLowerCase();
    if (query.isEmpty) return matriz;
    return VentasMatriz(
      columnas: matriz.columnas,
      filas: matriz.filas
          .where(
            (row) =>
                row.cliente.toLowerCase().contains(query) ||
                (row.idc?.toLowerCase().contains(query) ?? false) ||
                (row.suc?.toLowerCase().contains(query) ?? false),
          )
          .toList(growable: false),
    );
  }

  Widget _filters(List<String> rowsSucursales) {
    final sucursales = <String>[
      '',
      ...?ref.watch(ventasSucursalesProvider).valueOrNull,
    ];
    final years = List<int>.generate(6, (index) => DateTime.now().year - index);
    final comparisons = [
      '',
      ...years.skip(1).map((year) => '$year,${year + 1}'),
    ];
    final requiresProduct = _modo == 'clientes';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Filtros de consulta',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _quick('Año actual', _quickSelected('year'), _year),
                _quick('Mes actual', _quickSelected('month'), _month),
                _quick('Mes anterior', _quickSelected('previous'), _previous),
                _quick('Semana actual', _quickSelected('week'), _week),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _date('Desde', _filtros.desde, (value) {
                  if (value != null) {
                    setState(
                      () => _filtros = _filtros.copyWith(
                        desde: value.isAfter(_filtros.hasta)
                            ? _filtros.hasta
                            : value,
                      ),
                    );
                  }
                }),
                _date('Hasta', _filtros.hasta, (value) {
                  if (value != null) {
                    setState(
                      () => _filtros = _filtros.copyWith(
                        hasta: value.isBefore(_filtros.desde)
                            ? _filtros.desde
                            : value,
                      ),
                    );
                  }
                }),
                _drop(
                  'Modo',
                  _modo,
                  const [
                    DropdownMenuItem(
                      value: 'productos',
                      child: Text('Top productos / matriz por producto'),
                    ),
                    DropdownMenuItem(
                      value: 'clientes',
                      child: Text('Clientes por producto'),
                    ),
                  ],
                  (value) => _cambiarModo(value ?? 'productos'),
                  width: 245,
                ),
                _drop(
                  'Desglose',
                  _filtros.granularidad,
                  const [
                    DropdownMenuItem(
                      value: 'ANUAL',
                      child: Text('Anual / meses'),
                    ),
                    DropdownMenuItem(
                      value: 'MENSUAL',
                      child: Text('Mensual / días'),
                    ),
                    DropdownMenuItem(
                      value: 'SEMANAL',
                      child: Text('Semanal / días'),
                    ),
                    DropdownMenuItem(value: 'DIARIO', child: Text('Diario')),
                  ],
                  (value) => setState(
                    () => _filtros = _filtros.copyWith(
                      granularidad: value ?? 'ANUAL',
                    ),
                  ),
                  width: 155,
                ),
                _drop(
                  'Sucursal',
                  sucursales.contains(_filtros.suc) ? _filtros.suc : '',
                  [
                    ...sucursales.map(
                      (suc) => DropdownMenuItem(
                        value: suc,
                        child: Text(
                          suc.isEmpty
                              ? 'Todas'
                              : suc == 'CORDOBA'
                              ? 'Córdoba'
                              : suc,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  (value) => setState(
                    () => _filtros = _filtros.copyWith(suc: value ?? ''),
                  ),
                  width: 145,
                ),
                _productoAutocomplete(requiresProduct),
                _clienteAutocomplete(),
                _drop(
                  'Métrica de matriz',
                  _vista,
                  const [
                    DropdownMenuItem(value: 'monto', child: Text('Monto (\$)')),
                    DropdownMenuItem(
                      value: 'unidades',
                      child: Text('Unidades'),
                    ),
                  ],
                  (value) => setState(() {
                    _vista = value ?? 'monto';
                    _filtros = _filtros.copyWith(vista: _vista);
                  }),
                  width: 160,
                ),
                _drop(
                  'Comparar años',
                  _filtros.compararAnios,
                  comparisons
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(
                            value.isEmpty ? 'Sin comparación' : value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  (value) => setState(() {
                    _periodoDesde = '';
                    _periodoHasta = '';
                    _filtros = _filtros.copyWith(
                      compararAnios: value ?? '',
                      periodos: '',
                      granularidad: 'ANUAL',
                    );
                  }),
                  width: 190,
                ),
                _periodDropdown(
                  'Periodo desde',
                  _periodoDesde,
                  (value) => setState(() => _periodoDesde = value ?? ''),
                ),
                _periodDropdown(
                  'Periodo hasta',
                  _periodoHasta,
                  (value) => setState(() => _periodoHasta = value ?? ''),
                ),
                _monthSelector(),
                FilledButton.icon(
                  onPressed: _consultar,
                  icon: const Icon(Icons.search),
                  label: const Text('Consultar'),
                ),
                OutlinedButton.icon(
                  onPressed: _exportando ? null : _exportarPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Exportar PDF'),
                ),
                OutlinedButton.icon(
                  onPressed: _exportando ? null : _exportarExcel,
                  icon: const Icon(Icons.table_view),
                  label: const Text('Exportar Excel'),
                ),
                OutlinedButton.icon(
                  onPressed: _limpiar,
                  icon: const Icon(Icons.clear_all),
                  label: const Text('Limpiar filtros'),
                ),
              ],
            ),
            if (requiresProduct && _filtros.producto.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Selecciona un producto para consultar los clientes que lo compran.',
                  style: TextStyle(color: Color(0xff8a4b08)),
                ),
              ),
            const SizedBox(height: 10),
            _chips(),
          ],
        ),
      ),
    );
  }

  Widget _drop(
    String label,
    String value,
    List<DropdownMenuItem<String>> items,
    ValueChanged<String?> onChanged, {
    required double width,
  }) => SizedBox(
    width: width,
    child: DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: items.any((item) => item.value == value)
          ? value
          : items.first.value,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      items: items,
      onChanged: onChanged,
    ),
  );

  Widget _clienteAutocomplete() => SizedBox(
    width: 240,
    child: RawAutocomplete<VentasClienteOpcion>(
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        if (query.length < 2) {
          return const Iterable<VentasClienteOpcion>.empty();
        }
        return _clienteOptions.where(
          (item) => item.toString().toLowerCase().contains(query),
        );
      },
      displayStringForOption: (option) => option.cliente,
      onSelected: (option) => setState(() {
        _selectedCliente = option;
        _clienteText = option.cliente;
      }),
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) =>
          TextFormField(
            controller: controller,
            focusNode: focusNode,
            decoration: const InputDecoration(
              labelText: 'Cliente',
              hintText: 'Escribe para buscar y selecciona',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (value) {
              _clienteText = value;
              if (_selectedCliente != null &&
                  value != _selectedCliente!.cliente) {
                _selectedCliente = null;
              }
              _loadClientes(value);
            },
          ),
      optionsViewBuilder: (context, onSelected, options) => _optionsList(
        options,
        (option) => onSelected(option),
        (option) => option.toString(),
      ),
    ),
  );

  Widget _productoAutocomplete(bool required) => SizedBox(
    width: 300,
    child: RawAutocomplete<VentasProductoOpcion>(
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        if (query.length < 2) {
          return const Iterable<VentasProductoOpcion>.empty();
        }
        return _productoOptions.where(
          (item) => item.toString().toLowerCase().contains(query),
        );
      },
      displayStringForOption: (option) => option.titulo,
      onSelected: (option) => setState(() {
        _selectedProducto = option;
        _productoText = option.titulo;
      }),
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) =>
          TextFormField(
            controller: controller,
            focusNode: focusNode,
            decoration: InputDecoration(
              labelText: required ? 'Producto *' : 'Producto',
              hintText: 'Escribe para buscar y selecciona',
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) {
              _productoText = value;
              if (_selectedProducto != null &&
                  value != _selectedProducto!.titulo) {
                _selectedProducto = null;
              }
              _loadProductos(value);
            },
          ),
      optionsViewBuilder: (context, onSelected, options) => _optionsList(
        options,
        (option) => onSelected(option),
        (option) => option.titulo,
      ),
    ),
  );

  Widget _optionsList<T>(
    Iterable<T> options,
    ValueChanged<T> onSelected,
    String Function(T) label,
  ) => Material(
    elevation: 6,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 280),
      child: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: options.length,
        itemBuilder: (context, index) {
          final option = options.elementAt(index);
          return ListTile(
            dense: true,
            title: Text(label(option)),
            onTap: () => onSelected(option),
          );
        },
      ),
    ),
  );

  Future<void> _loadClientes(String value) async {
    final query = value.trim();
    if (query.length < 2) return;
    final request = ++_clienteSearchRequest;
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      final result = await ref
          .read(ventasApiProvider)
          .searchClientes(query, suc: _filtros.suc);
      if (mounted && request == _clienteSearchRequest) {
        setState(() => _clienteOptions = result);
      }
    } catch (_) {}
  }

  Future<void> _loadProductos(String value) async {
    final query = value.trim();
    if (query.length < 2) return;
    final request = ++_productoSearchRequest;
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      final result = await ref
          .read(ventasApiProvider)
          .searchProductos(query, suc: _filtros.suc);
      if (mounted && request == _productoSearchRequest) {
        setState(() => _productoOptions = result);
      }
    } catch (_) {}
  }

  Widget _quick(String label, bool selected, VoidCallback action) =>
      OutlinedButton(
        onPressed: action,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? const Color(0xffdbeafe) : null,
          foregroundColor: selected ? const Color(0xff12345b) : null,
          side: BorderSide(
            color: selected ? const Color(0xff12345b) : const Color(0xff6f8eac),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.check, size: 16),
              ),
            Text(label),
          ],
        ),
      );

  Widget _date(
    String label,
    DateTime value,
    ValueChanged<DateTime?> onChanged,
  ) => OutlinedButton.icon(
    onPressed: () async {
      final date = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDate: value,
      );
      onChanged(date);
    },
    icon: const Icon(Icons.calendar_month),
    label: Text('$label: ${_formatDate(value)}'),
  );

  Widget _periodDropdown(
    String label,
    String value,
    ValueChanged<String?> onChanged,
  ) => SizedBox(
    width: 185,
    child: DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: ['', ..._periodOptions()].contains(value) ? value : '',
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      items: ['', ..._periodOptions()]
          .map(
            (item) => DropdownMenuItem(
              value: item,
              child: Text(
                item.isEmpty ? 'Seleccionar' : _periodLabel(item),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    ),
  );

  Widget _monthSelector() => OutlinedButton.icon(
    onPressed: () async {
      final selected = {..._mesesIncluidos};
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, dialogSetState) => AlertDialog(
            title: const Text('Meses incluidos'),
            content: SizedBox(
              width: 340,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var month = 1; month <= 12; month++)
                      CheckboxListTile(
                        dense: true,
                        value: selected.contains(month),
                        title: Text(_monthName(month)),
                        onChanged: (value) => dialogSetState(
                          () => value == true
                              ? selected.add(month)
                              : selected.remove(month),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  setState(() => _mesesIncluidos = selected);
                  Navigator.pop(dialogContext);
                },
                child: const Text('Aplicar'),
              ),
            ],
          ),
        ),
      );
    },
    icon: const Icon(Icons.calendar_month),
    label: Text('Meses: ${_mesesIncluidos.length}/12'),
  );

  Widget _chips() {
    final values = <String>[
      'Modo: ${_modo == 'productos' ? 'Productos más vendidos' : 'Clientes por producto'}',
      'Periodo: ${_formatDate(_filtros.desde)} a ${_formatDate(_filtros.hasta)}',
      'Desglose: ${_granularity(_filtros.granularidad)}',
      'Sucursal: ${_filtros.suc.isEmpty ? 'Todas' : _filtros.suc}',
      'Métrica: ${_vista == 'monto' ? 'Monto (\$)' : 'Unidades'}',
      if (_filtros.cliente.isNotEmpty) 'Cliente: ${_filtros.cliente}',
      if (_filtros.producto.isNotEmpty) 'Producto: ${_filtros.producto}',
      if (_filtros.compararAnios.isNotEmpty)
        'Comparación: ${_filtros.compararAnios}',
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: values
          .map(
            (value) => Chip(
              avatar: const Icon(Icons.filter_alt_outlined, size: 16),
              label: Text(value),
            ),
          )
          .toList(),
    );
  }

  Widget _summary(String title, String value) => SizedBox(
    width: 260,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _productMatrix(VentasMatrizProductos matriz) {
    final total = matriz.filas.fold<double>(
      0,
      (sum, row) => sum + row.totalVenta,
    );
    final cells = <List<Widget>>[];
    final actions = <VoidCallback?>[];
    cells.add([
      _cell('ARTÍCULO', 125, bold: true),
      _cell('PRODUCTO', 310, bold: true),
      _cell('SUCURSAL', 120, bold: true),
      ..._periodCells(matriz.columnas, bold: true),
      _cell(_vista == 'monto' ? 'TOTAL \$' : 'TOTAL UNIDADES', 145, bold: true),
    ]);
    for (final row in matriz.filas) {
      actions.add(() => _abrirAnalisisProducto(row));
      cells.add([
        _cell(
          row.art ?? row.upc ?? '',
          125,
          trailingIcon: Icons.people_alt_outlined,
        ),
        _cell(row.producto, 310),
        _cell(row.suc ?? '', 120),
        ..._periodCells(matriz.columnas, row: row),
        _cell(
          _vista == 'monto'
              ? _money(row.totalVenta)
              : formatVentasNumber(row.totalUnidades),
          145,
        ),
      ]);
    }
    cells.add([
      _cell('', 125),
      _cell('TOTAL GENERAL', 310, bold: true),
      _cell('', 120),
      ..._periodTotals(matriz),
      _cell(
        _vista == 'monto'
            ? _money(total)
            : matriz.filas
                  .fold<double>(0, (s, r) => s + r.totalUnidades)
                  .toStringAsFixed(2),
        145,
        bold: true,
      ),
    ]);
    actions.add(null);
    return _table(
      cells,
      _productWidth(matriz.columnas.length),
      rowActions: actions,
    );
  }

  List<Widget> _periodCells(
    List<VentasMatrizColumna> columns, {
    VentasProductoMatriz? row,
    bool bold = false,
  }) => [
    for (final column in columns) ...[
      _cell(
        bold
            ? (_vista == 'monto'
                  ? '${column.label} \$'
                  : '${column.label} Unidades')
            : (_vista == 'monto'
                  ? _money(row?.valores[column.key] ?? 0)
                  : formatVentasNumber(row?.unidades[column.key] ?? 0)),
        145,
        bold: bold,
      ),
    ],
  ];

  List<Widget> _periodTotals(VentasMatrizProductos matriz) => [
    for (final column in matriz.columnas) ...[
      _cell(
        _vista == 'monto'
            ? _money(
                matriz.filas.fold<double>(
                  0,
                  (s, r) => s + (r.valores[column.key] ?? 0),
                ),
              )
            : matriz.filas
                  .fold<double>(0, (s, r) => s + (r.unidades[column.key] ?? 0))
                  .toStringAsFixed(2),
        145,
        bold: true,
      ),
    ],
  ];

  Widget _clientMatrix(VentasMatriz matriz) {
    final grandTotal = matriz.filas.fold<double>(
      0,
      (sum, row) => sum + row.total,
    );
    final cells = <List<Widget>>[];
    final actions = <VoidCallback?>[];
    cells.add([
      _cell('CLIENT ID', 140, bold: true),
      _cell('CLIENTE', 300, bold: true),
      _cell('SUCURSAL', 120, bold: true),
      ..._clientPeriodCells(matriz.columnas, bold: true),
      _cell(_vista == 'monto' ? 'TOTAL \$' : 'TOTAL UNIDADES', 145, bold: true),
      _cell('% PARTICIPACIÓN', 150, bold: true),
    ]);
    for (final row in matriz.filas) {
      actions.add(() => _abrirAnalisisCliente(row));
      cells.add([
        _cell(row.idc ?? '', 140),
        _cell(row.cliente, 300, trailingIcon: Icons.bar_chart_outlined),
        _cell(row.suc ?? '', 120),
        ..._clientPeriodCells(matriz.columnas, row: row),
        _cell(
          _vista == 'monto'
              ? _money(row.total)
              : formatVentasNumber(row.totalUnidades),
          145,
        ),
        _cell(
          grandTotal == 0
              ? '0.00%'
              : '${(row.total / grandTotal * 100).toStringAsFixed(2)}%',
          150,
        ),
      ]);
    }
    cells.add([
      _cell('', 140),
      _cell('TOTAL GENERAL', 300, bold: true),
      _cell('', 120),
      ..._clientPeriodTotals(matriz),
      _cell(
        _vista == 'monto'
            ? _money(grandTotal)
            : matriz.filas
                  .fold<double>(0, (s, r) => s + r.totalUnidades)
                  .toStringAsFixed(2),
        145,
        bold: true,
      ),
      _cell('100.00%', 150, bold: true),
    ]);
    actions.add(null);
    return _table(
      cells,
      _clientWidth(matriz.columnas.length),
      rowActions: actions,
    );
  }

  List<Widget> _clientPeriodCells(
    List<VentasMatrizColumna> columns, {
    VentasMatrizFila? row,
    bool bold = false,
  }) => [
    for (final column in columns) ...[
      _cell(
        bold
            ? (_vista == 'monto'
                  ? '${column.label} \$'
                  : '${column.label} Unidades')
            : (_vista == 'monto'
                  ? _money(row?.valores[column.key] ?? 0)
                  : formatVentasNumber(row?.unidades[column.key] ?? 0)),
        145,
        bold: bold,
      ),
    ],
  ];

  List<Widget> _clientPeriodTotals(VentasMatriz matriz) => [
    for (final column in matriz.columnas) ...[
      _cell(
        _vista == 'monto'
            ? _money(
                matriz.filas.fold<double>(
                  0,
                  (s, r) => s + (r.valores[column.key] ?? 0),
                ),
              )
            : matriz.filas
                  .fold<double>(0, (s, r) => s + (r.unidades[column.key] ?? 0))
                  .toStringAsFixed(2),
        145,
        bold: true,
      ),
    ],
  ];

  Widget _table(
    List<List<Widget>> rows,
    double width, {
    List<VoidCallback?>? rowActions,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          height: 590,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                ...ScrollConfiguration.of(context).dragDevices,
                PointerDeviceKind.mouse,
              },
            ),
            child: Scrollbar(
              controller: _horizontalController,
              thumbVisibility: true,
              trackVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.top,
              child: SingleChildScrollView(
                controller: _horizontalController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 14, bottom: 14),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Container(
                        color: const Color(0xffe7edf5),
                        child: Row(children: rows.first),
                      ),
                      Expanded(
                        child: Scrollbar(
                          controller: _verticalController,
                          thumbVisibility: true,
                          trackVisibility: true,
                          child: ListView.builder(
                            controller: _verticalController,
                            itemCount: rows.length - 1,
                            itemExtent: 56,
                            itemBuilder: (context, index) {
                              final action =
                                  rowActions != null &&
                                      index < rowActions.length
                                  ? rowActions[index]
                                  : null;
                              final row = Container(
                                color: index == rows.length - 2
                                    ? const Color(0xffd9e4f2)
                                    : null,
                                child: Row(children: rows[index + 1]),
                              );
                              return action == null
                                  ? row
                                  : MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: InkWell(
                                        onTap: action,
                                        hoverColor: const Color(0xffeaf2fb),
                                        child: row,
                                      ),
                                    );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(
    String text,
    double width, {
    bool bold = false,
    IconData? trailingIcon,
  }) => Container(
    width: width,
    height: 56,
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0xffd5dfea))),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        if (trailingIcon != null)
          Icon(trailingIcon, size: 16, color: const Color(0xff365d86)),
      ],
    ),
  );

  double _productWidth(int periods) => 125 + 310 + 120 + periods * 145 + 145;
  double _clientWidth(int periods) =>
      140 + 300 + 120 + periods * 145 + 145 + 150;

  void _abrirAnalisisCliente(VentasMatrizFila row) {
    final id = row.idc?.trim() ?? '';
    if (id.isEmpty) return;
    final query = <String, String>{
      'cliente': row.cliente,
      'desde': _formatDate(_filtros.desde),
      'hasta': _formatDate(_filtros.hasta),
      'granularidad': _filtros.granularidad,
      if (_filtros.suc.isNotEmpty) 'suc': _filtros.suc,
      if (_filtros.producto.isNotEmpty) 'producto': _filtros.producto,
      if (_filtros.productoId.isNotEmpty) 'productoId': _filtros.productoId,
      if (_filtros.compararAnios.isNotEmpty)
        'compararAnios': _filtros.compararAnios,
      if (_filtros.periodos.isNotEmpty) 'periodos': _filtros.periodos,
      if (_filtros.excluirMeses.isNotEmpty)
        'excluirMeses': _filtros.excluirMeses,
    };
    context.push(
      Uri(
        path: '/modulos/ventas/clientes/analisis/$id',
        queryParameters: query,
      ).toString(),
    );
  }

  Widget _topClientesChart(VentasMatriz matriz) {
    if (matriz.filas.isEmpty) return const SizedBox.shrink();
    double valueOf(VentasMatrizFila row) =>
        _vista == 'monto' ? row.total : row.totalUnidades;
    final rows = [...matriz.filas]
      ..sort((a, b) => valueOf(b).compareTo(valueOf(a)));
    final top = rows.take(10).toList(growable: false);
    final maxY = top.fold<double>(0, (max, row) => math.max(max, valueOf(row)));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Top clientes del producto seleccionado',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Haz clic en una fila de la matriz para cambiar de producto.',
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 300,
              child: BarChart(
                BarChartData(
                  maxY: maxY <= 0 ? 1 : maxY * 1.18,
                  barGroups: [
                    for (var index = 0; index < top.length; index++)
                      BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY: valueOf(top[index]),
                            width: 24,
                            color: const Color(0xff12345b),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                  gridData: const FlGridData(show: true),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      maxContentWidth: 260,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                          BarTooltipItem(
                            '${top[groupIndex].cliente}\n${_vista == 'monto' ? _money(rod.toY) : '${formatVentasNumber(rod.toY)} unidades'}',
                            const TextStyle(color: Colors.white),
                          ),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 60,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= top.length) {
                            return const SizedBox.shrink();
                          }
                          final name = top[index].cliente;
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              name.length > 11
                                  ? '${name.substring(0, 11)}…'
                                  : name,
                              style: const TextStyle(fontSize: 9),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _abrirAnalisisProducto(VentasProductoMatriz row) {
    final rawId = (row.art ?? row.upc ?? '').trim();
    if (rawId.isEmpty) return;
    final tipo = row.art?.trim().isNotEmpty == true ? 'ART' : 'UPC';
    final productoId = '$tipo:$rawId';
    setState(() {
      _modo = 'clientes';
      _matrizBusquedaController.clear();
      _selectedCliente = null;
      _selectedProducto = VentasProductoOpcion(
        art: row.art,
        upc: row.upc,
        descripcion: row.producto,
        valorExacto: productoId,
      );
      _productoText = row.producto;
      _filtros = _filtros.copyWith(
        cliente: '',
        clienteId: '',
        producto: row.producto,
        productoId: productoId,
      );
    });
  }

  void _cambiarModo(String modo) {
    setState(() {
      _modo = modo;
      _clienteText = '';
      _productoText = '';
      _selectedCliente = null;
      _selectedProducto = null;
      _clienteOptions = const [];
      _productoOptions = const [];
      _filtros = _filtros.copyWith(
        cliente: '',
        clienteId: '',
        producto: '',
        productoId: '',
      );
    });
  }

  void _consultar() {
    final productoTexto = _productoText.trim();
    final clienteTexto = _clienteText.trim();
    if (_modo == 'clientes' && _selectedProducto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Busca y selecciona un producto de la lista para consultar sus clientes.',
          ),
        ),
      );
      return;
    }
    if (productoTexto.isNotEmpty && _selectedProducto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona un producto de la lista de coincidencias.'),
        ),
      );
      return;
    }
    if (clienteTexto.isNotEmpty && _selectedCliente == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona un cliente de la lista de coincidencias.'),
        ),
      );
      return;
    }
    final usarPeriodosExactos = _filtros.granularidad == 'ANUAL';
    final periodoDesde = _monthStart(_periodoDesde);
    final periodoHasta = _monthEnd(_periodoHasta);
    setState(
      () => _filtros = _filtros.copyWith(
        desde: usarPeriodosExactos || periodoDesde == null
            ? null
            : periodoDesde,
        hasta: usarPeriodosExactos || periodoHasta == null
            ? null
            : periodoHasta,
        cliente: _selectedCliente?.cliente ?? '',
        clienteId: _selectedCliente?.idc ?? '',
        producto: _selectedProducto?.titulo ?? '',
        productoId: _selectedProducto?.valorExacto ?? '',
        periodos: usarPeriodosExactos ? _buildPeriodos() : '',
        excluirMeses: _excludedMonths(),
        compararAnios: _filtros.compararAnios,
      ),
    );
  }

  void _limpiar() {
    final now = DateTime.now();
    setState(() {
      _clienteText = '';
      _productoText = '';
      _selectedCliente = null;
      _selectedProducto = null;
      _clienteOptions = const [];
      _productoOptions = const [];
      _modo = 'productos';
      _vista = 'monto';
      _periodoDesde = '';
      _periodoHasta = '';
      _mesesIncluidos = {for (var i = 1; i <= 12; i++) i};
      _filtros = VentasFiltros(
        desde: DateTime(now.year, 1, 1),
        hasta: DateTime(now.year, now.month, now.day),
        vista: 'monto',
      );
    });
  }

  void _setDates(DateTime desde, DateTime hasta, String granularity) =>
      setState(
        () => _filtros = _filtros.copyWith(
          desde: desde,
          hasta: hasta,
          granularidad: granularity,
          periodos: '',
          compararAnios: '',
        ),
      );
  void _year() {
    final n = DateTime.now();
    _setDates(
      DateTime(n.year, 1, 1),
      DateTime(n.year, n.month, n.day),
      'ANUAL',
    );
  }

  void _month() {
    final n = DateTime.now();
    _setDates(
      DateTime(n.year, n.month, 1),
      DateTime(n.year, n.month, n.day),
      'MENSUAL',
    );
  }

  void _previous() {
    final n = DateTime.now();
    final d = DateTime(n.year, n.month - 1, 1);
    _setDates(d, DateTime(d.year, d.month + 1, 0), 'MENSUAL');
  }

  void _week() {
    final n = DateTime.now();
    final d = n.subtract(Duration(days: n.weekday - 1));
    _setDates(
      DateTime(d.year, d.month, d.day),
      DateTime(d.year, d.month, d.day + 6),
      'SEMANAL',
    );
  }

  bool _quickSelected(String type) {
    final n = DateTime.now();
    bool same(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    if (type == 'year') {
      return _filtros.granularidad == 'ANUAL' &&
          same(_filtros.desde, DateTime(n.year, 1, 1)) &&
          same(_filtros.hasta, DateTime(n.year, n.month, n.day));
    }
    if (type == 'month') {
      return _filtros.granularidad == 'MENSUAL' &&
          same(_filtros.desde, DateTime(n.year, n.month, 1)) &&
          same(_filtros.hasta, DateTime(n.year, n.month, n.day));
    }
    if (type == 'previous') {
      final d = DateTime(n.year, n.month - 1, 1);
      return _filtros.granularidad == 'MENSUAL' &&
          same(_filtros.desde, d) &&
          same(_filtros.hasta, DateTime(d.year, d.month + 1, 0));
    }
    final d = n.subtract(Duration(days: n.weekday - 1));
    return _filtros.granularidad == 'SEMANAL' &&
        same(_filtros.desde, DateTime(d.year, d.month, d.day)) &&
        same(_filtros.hasta, DateTime(d.year, d.month, d.day + 6));
  }

  List<String> _periodOptions() {
    final n = DateTime.now();
    return [
      for (var year = n.year - 6; year <= n.year; year++)
        for (var month = 1; month <= 12; month++)
          '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}',
    ];
  }

  String _buildPeriodos() {
    if (_periodoDesde.isEmpty || _periodoHasta.isEmpty) return '';
    var d = DateTime(
      int.parse(_periodoDesde.substring(0, 4)),
      int.parse(_periodoDesde.substring(5)),
    );
    final end = DateTime(
      int.parse(_periodoHasta.substring(0, 4)),
      int.parse(_periodoHasta.substring(5)),
    );
    final values = <String>[];
    while (!d.isAfter(end)) {
      values.add(
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}',
      );
      d = DateTime(d.year, d.month + 1);
    }
    return values.join(',');
  }

  DateTime? _monthStart(String value) {
    if (value.length != 7) return null;
    return DateTime(
      int.parse(value.substring(0, 4)),
      int.parse(value.substring(5)),
      1,
    );
  }

  DateTime? _monthEnd(String value) {
    final start = _monthStart(value);
    return start == null ? null : DateTime(start.year, start.month + 1, 0);
  }

  String _excludedMonths() => [
    for (var month = 1; month <= 12; month++)
      if (!_mesesIncluidos.contains(month)) month,
  ].join(',');
  String _periodLabel(String value) {
    if (value.length != 7) return 'Seleccionar';
    const names = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    return '${names[int.parse(value.substring(5)) - 1]} ${value.substring(0, 4)}';
  }

  String _monthName(int month) => const [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ][month - 1];
  String _granularity(String value) => switch (value) {
    'MENSUAL' => 'Mensual / días',
    'SEMANAL' => 'Semanal / días',
    'DIARIO' => 'Diario',
    _ => 'Anual / meses',
  };
  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  String _money(double value) => formatVentasMoney(value);

  Future<void> _exportarPdf() async {
    setState(() => _exportando = true);
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!mounted) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportPdf(
            tipo: _modo == 'productos' ? 'productos' : 'clientes',
            filtros: _filtros,
          );
      if (!mounted) return;
      final permission = ref.read(ventasCrudPermissionProvider);
      if (permission.isLoading ||
          permission.hasError ||
          permission.asData?.value.canRead != true) {
        return;
      }
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'analisis_productos_clientes_${_formatDate(DateTime.now())}.pdf',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo exportar: $error')));
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  Future<void> _exportarExcel() async {
    setState(() => _exportando = true);
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!mounted) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportExcel(
            tipo: _modo == 'productos' ? 'productos' : 'clientes',
            filtros: _filtros,
          );
      if (!mounted) return;
      final permission = ref.read(ventasCrudPermissionProvider);
      if (permission.isLoading ||
          permission.hasError ||
          permission.asData?.value.canRead != true) {
        return;
      }
      await getExcelExporter().save(
        bytes,
        'analisis_productos_clientes_${_formatDate(DateTime.now())}.xlsx',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo exportar: $error')));
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }
}
