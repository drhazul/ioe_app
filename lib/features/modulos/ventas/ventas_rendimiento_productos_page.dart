import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ioe_app/core/app_theme.dart';

import 'ventas_models.dart';
import 'ventas_formatters.dart';
import 'ventas_providers.dart';
import 'ventas_skeleton.dart';

class VentasRendimientoProductosPage extends ConsumerStatefulWidget {
  const VentasRendimientoProductosPage({super.key});

  @override
  ConsumerState<VentasRendimientoProductosPage> createState() =>
      _VentasRendimientoProductosPageState();
}

class _VentasRendimientoProductosPageState
    extends ConsumerState<VentasRendimientoProductosPage> {
  late VentasFiltros _filtros;
  final _productoController = TextEditingController();
  final _variacionController = TextEditingController();
  final _margenController = TextEditingController();
  final _matrixHorizontalController = ScrollController();
  String _estadoFiltro = 'TODOS';
  String _costoFiltro = 'TODOS';
  String _ordenFiltro = 'VENTA';
  static const _sucursales = [
    '',
    'DF01',
    'DF04',
    'DF05',
    'DF06',
    'DF14',
    'DF16',
    'DF24',
    'CORDOBA',
  ];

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
    _productoController.dispose();
    _variacionController.dispose();
    _margenController.dispose();
    _matrixHorizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ventasRendimientoProductosProvider(_filtros));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rendimiento y rentabilidad de productos'),
        actions: [
          IconButton(
            onPressed: () => context.go('/modulos/ventas'),
            icon: const Icon(Icons.home_outlined),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.canvas, AppColors.canvasAlt],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: async.when(
          loading: () => const VentasSkeleton(),
          error: (e, _) =>
              Center(child: Text('No se pudo consultar el rendimiento: $e')),
          data: _body,
        ),
      ),
    );
  }

  Widget _body(VentasRendimientoProductos data) => RefreshIndicator(
    onRefresh: () async {
      ref.invalidate(ventasRendimientoProductosProvider(_filtros));
      await ref.read(ventasRendimientoProductosProvider(_filtros).future);
    },
    child: Builder(
      builder: (_) {
        final rows = _filteredRows(data.filas);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _filters(),
            const SizedBox(height: 16),
            _intro(data),
            const SizedBox(height: 16),
            _filterPanel(data.filas.length, rows.length),
            const SizedBox(height: 16),
            _summaryFor(rows),
            const SizedBox(height: 20),
            _charts(rows),
            const SizedBox(height: 20),
            _matrix(rows),
          ],
        );
      },
    ),
  );

  Widget _filters() => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const SizedBox(
            width: double.infinity,
            child: Text(
              'Periodo y alcance',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          _dateButton('Desde', _filtros.desde, (date) {
            if (date != null) {
              setState(
                () => _filtros = _filtros.copyWith(
                  desde: date.isAfter(_filtros.hasta) ? _filtros.hasta : date,
                ),
              );
            }
          }),
          _dateButton('Hasta', _filtros.hasta, (date) {
            if (date != null) {
              setState(
                () => _filtros = _filtros.copyWith(
                  hasta: date.isBefore(_filtros.desde) ? _filtros.desde : date,
                ),
              );
            }
          }),
          SizedBox(
            width: 190,
            child: DropdownButtonFormField<String>(
              key: ValueKey(_filtros.suc),
              initialValue: _filtros.suc,
              decoration: const InputDecoration(labelText: 'Sucursal'),
              items: _sucursales
                  .map(
                    (suc) => DropdownMenuItem(
                      value: suc,
                      child: Text(
                        suc.isEmpty
                            ? 'Todas'
                            : suc == 'CORDOBA'
                            ? 'Córdoba'
                            : suc,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(
                () => _filtros = _filtros.copyWith(suc: value ?? ''),
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: () =>
                ref.invalidate(ventasRendimientoProductosProvider(_filtros)),
            icon: const Icon(Icons.search),
            label: const Text('Analizar'),
          ),
        ],
      ),
    ),
  );

  Widget _dateButton(
    String label,
    DateTime date,
    ValueChanged<DateTime?> onChanged,
  ) => OutlinedButton.icon(
    onPressed: () async {
      final value = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDate: date,
      );
      onChanged(value);
    },
    icon: const Icon(Icons.calendar_today_outlined, size: 17),
    label: Text('$label ${_formatDate(date)}'),
  );

  Widget _filterPanel(int total, int visible) {
    final states = ['TODOS', 'ALZA', 'BAJA', 'ESTABLE'];
    final costStates = ['TODOS', 'CON COSTO', 'SIN COSTO'];
    final orderOptions = const {
      'VENTA': 'Venta neta',
      'UTILIDAD': 'Utilidad',
      'UNIDADES': 'Unidades',
      'MARGEN': 'Margen',
      'VARIACION': 'Variación',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filtros de seguimiento',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${formatVentasNumber(visible, decimals: 0)} de ${formatVentasNumber(total, decimals: 0)}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 260,
                  child: TextField(
                    controller: _productoController,
                    decoration: const InputDecoration(
                      labelText: 'Buscar producto, artículo o UPC',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                SizedBox(
                  width: 165,
                  child: DropdownButtonFormField<String>(
                    initialValue: _estadoFiltro,
                    decoration: const InputDecoration(labelText: 'Tendencia'),
                    items: states
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _estadoFiltro = value ?? 'TODOS'),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<String>(
                    initialValue: _costoFiltro,
                    decoration: const InputDecoration(
                      labelText: 'Costo registrado',
                    ),
                    items: costStates
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _costoFiltro = value ?? 'TODOS'),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: TextField(
                    controller: _variacionController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Variación mínima %',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: TextField(
                    controller: _margenController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Margen mínimo %',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    initialValue: _ordenFiltro,
                    decoration: const InputDecoration(labelText: 'Ordenar por'),
                    items: orderOptions.entries
                        .map(
                          (entry) => DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _ordenFiltro = value ?? 'VENTA'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    _productoController.clear();
                    _variacionController.clear();
                    _margenController.clear();
                    setState(() {
                      _estadoFiltro = 'TODOS';
                      _costoFiltro = 'TODOS';
                      _ordenFiltro = 'VENTA';
                    });
                  },
                  icon: const Icon(Icons.clear),
                  label: const Text('Limpiar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<VentasRendimientoProducto> _filteredRows(
    List<VentasRendimientoProducto> source,
  ) {
    final search = _productoController.text.trim().toUpperCase();
    final minVariation =
        double.tryParse(_variacionController.text.replaceAll(',', '.')) ??
        -double.infinity;
    final minMargin =
        double.tryParse(_margenController.text.replaceAll(',', '.')) ??
        -double.infinity;
    final rows = source.where((row) {
      final matchesSearch =
          search.isEmpty ||
          '${row.producto} ${row.art ?? ''} ${row.upc ?? ''}'
              .toUpperCase()
              .contains(search);
      final matchesState =
          _estadoFiltro == 'TODOS' || row.estado == _estadoFiltro;
      final matchesCost =
          _costoFiltro == 'TODOS' ||
          (_costoFiltro == 'CON COSTO' && row.costoDisponible) ||
          (_costoFiltro == 'SIN COSTO' && !row.costoDisponible);
      return matchesSearch &&
          matchesState &&
          matchesCost &&
          row.variacionVenta.abs() >= minVariation &&
          row.margen >= minMargin;
    }).toList();
    rows.sort((a, b) {
      final av = _sortValue(a);
      final bv = _sortValue(b);
      return bv.compareTo(av);
    });
    return rows;
  }

  double _sortValue(VentasRendimientoProducto row) => switch (_ordenFiltro) {
    'UTILIDAD' => row.utilidad,
    'UNIDADES' => row.unidades,
    'MARGEN' => row.margen,
    'VARIACION' => row.variacionVenta,
    _ => row.ventaNeta,
  };

  Widget _summaryFor(List<VentasRendimientoProducto> rows) {
    final ventas = rows.fold<double>(0, (sum, row) => sum + row.ventaNeta);
    final unidades = rows.fold<double>(0, (sum, row) => sum + row.unidades);
    final utilidad = rows.fold<double>(0, (sum, row) => sum + row.utilidad);
    final margen = ventas == 0 ? 0 : utilidad / ventas * 100;
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        _kpi(
          'Productos filtrados',
          _number(rows.length.toDouble()),
          Icons.inventory_2_outlined,
        ),
        _kpi(
          'Venta neta',
          _money(ventas),
          Icons.attach_money,
          color: Colors.blue,
        ),
        _kpi('Unidades', _number(unidades), Icons.shopping_cart_outlined),
        _kpi(
          'Utilidad bruta',
          _money(utilidad),
          Icons.trending_up,
          color: Colors.green,
        ),
        _kpi(
          'Margen',
          '${margen.toStringAsFixed(2)}%',
          Icons.percent,
          color: Colors.deepPurple,
        ),
        _kpi(
          'Alza / baja',
          '${_number(rows.where((row) => row.estado == 'ALZA').length.toDouble())} / ${_number(rows.where((row) => row.estado == 'BAJA').length.toDouble())}',
          Icons.compare_arrows,
        ),
      ],
    );
  }

  Widget _intro(VentasRendimientoProductos data) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rendimiento, tendencia y margen',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Compara el periodo seleccionado contra el periodo inmediatamente anterior. Se excluyen sucursales inactivas y movimientos de abono a crédito.',
          ),
          const SizedBox(height: 6),
          Text(
            data.resumen['productosConCosto'] == data.filas.length
                ? 'El margen se calcula con el costo unitario CTOP del catálogo de artículos.'
                : 'El margen se calcula solo donde existe costo CTOP; los artículos sin costo se identifican en la matriz.',
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
    ),
  );

  Widget _kpi(String label, String value, IconData icon, {Color? color}) {
    final tint = color ?? AppColors.navy;
    return SizedBox(
      width: 235,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: tint, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: tint,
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
  }

  Widget _charts(List<VentasRendimientoProducto> rows) {
    final top = [...rows]..sort((a, b) => b.ventaNeta.compareTo(a.ventaNeta));
    final utilidad = [...rows]
      ..sort((a, b) => b.utilidad.compareTo(a.utilidad));
    return Column(
      children: [
        _chartCard(
          'Top productos por venta neta',
          top.take(10).toList(),
          (row) => row.ventaNeta,
        ),
        const SizedBox(height: 16),
        _chartCard(
          'Productos con mayor utilidad monetaria',
          utilidad.take(10).toList(),
          (row) => row.utilidad,
        ),
      ],
    );
  }

  Widget _chartCard(
    String title,
    List<VentasRendimientoProducto> rows,
    double Function(VentasRendimientoProducto) valueOf,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 280,
            child: rows.isEmpty
                ? const Center(child: Text('Sin datos'))
                : BarChart(
                    BarChartData(
                      maxY:
                          rows
                              .map((e) => valueOf(e).abs())
                              .fold<double>(0, math.max) *
                          1.2,
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          maxContentWidth: 260,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final name =
                                groupIndex >= 0 && groupIndex < rows.length
                                ? rows[groupIndex].producto
                                : 'Producto';
                            return BarTooltipItem(
                              '$name\n${_money(rod.toY)}',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 42,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= rows.length) {
                                return const SizedBox.shrink();
                              }
                              final name = rows[i].producto.length > 12
                                  ? '${rows[i].producto.substring(0, 12)}…'
                                  : rows[i].producto;
                              return SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  name,
                                  style: const TextStyle(fontSize: 9),
                                ),
                              );
                            },
                          ),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 48,
                          ),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < rows.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: valueOf(rows[i]),
                                width: 18,
                                borderRadius: BorderRadius.circular(4),
                                color: AppColors.navy,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    ),
  );

  Widget _matrix(List<VentasRendimientoProducto> rows) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Matriz de rendimiento por producto',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Venta, unidades, utilidad y variación. Desliza horizontalmente para ver todos los indicadores.',
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: math.min(620, 58 + rows.length * 46.0),
            child: Scrollbar(
              controller: _matrixHorizontalController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _matrixHorizontalController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 1480,
                  child: Column(
                    children: [
                      _row([
                        'PRODUCTO',
                        'ARTÍCULO',
                        'UNIDADES',
                        'VENTA NETA',
                        'COSTO',
                        'UTILIDAD',
                        'MARGEN',
                        'VARIACIÓN',
                        'ESTADO',
                      ], header: true),
                      Expanded(
                        child: ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (_, i) {
                            final row = rows[i];
                            return _row([
                              row.producto,
                              row.art ?? row.upc ?? '-',
                              _number(row.unidades),
                              _money(row.ventaNeta),
                              row.costoDisponible
                                  ? _money(row.costoTotal)
                                  : 'Sin costo',
                              _money(row.utilidad),
                              '${formatVentasNumber(row.margen)}%',
                              '${formatVentasNumber(row.variacionVenta, decimals: 1)}%',
                              row.estado,
                            ]);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _row(List<String> cells, {bool header = false}) => Container(
    height: 46,
    color: header ? AppColors.navy : null,
    child: Row(
      children: [
        for (var i = 0; i < cells.length; i++)
          SizedBox(
            width: <double>[300, 130, 120, 145, 145, 145, 105, 120, 110][i],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Text(
                cells[i],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: header ? Colors.white : AppColors.ink,
                  fontWeight: header ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  String _formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _money(double? value) => formatVentasMoney(value ?? 0);
  String _number(double? value) => formatVentasNumber(value ?? 0);
}
