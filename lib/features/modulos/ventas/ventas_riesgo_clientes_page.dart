import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ioe_app/core/app_theme.dart';

import 'ventas_models.dart';
import 'ventas_formatters.dart';
import 'ventas_providers.dart';
import 'ventas_skeleton.dart';

class VentasRiesgoClientesPage extends ConsumerStatefulWidget {
  const VentasRiesgoClientesPage({super.key});

  @override
  ConsumerState<VentasRiesgoClientesPage> createState() =>
      _VentasRiesgoClientesPageState();
}

class _VentasRiesgoClientesPageState
    extends ConsumerState<VentasRiesgoClientesPage> {
  late VentasFiltros _filtros;
  final _chartController = ScrollController();
  final _matrixHorizontalController = ScrollController();
  final _matrixVerticalController = ScrollController();
  final _busquedaController = TextEditingController();
  final _variacionMinController = TextEditingController();
  final _diasMinController = TextEditingController();
  String _nivel = 'TODOS';
  String _estadoCompra = 'TODOS';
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
      granularidad: 'ANUAL',
    );
  }

  @override
  void dispose() {
    _chartController.dispose();
    _matrixHorizontalController.dispose();
    _matrixVerticalController.dispose();
    _busquedaController.dispose();
    _variacionMinController.dispose();
    _diasMinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ventasRiesgoClientesProvider(_filtros));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riesgo comercial de clientes'),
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
          error: (error, _) =>
              Center(child: Text('No se pudo consultar el riesgo: $error')),
          data: _body,
        ),
      ),
    );
  }

  Widget _body(VentasRiesgoClientes data) => RefreshIndicator(
    onRefresh: () async {
      ref.invalidate(ventasRiesgoClientesProvider(_filtros));
      await ref.read(ventasRiesgoClientesProvider(_filtros).future);
    },
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _filters(),
        const SizedBox(height: 16),
        _intro(data),
        const SizedBox(height: 16),
        _customFilters(data.clientes.length),
        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            final clientes = _applyFilters(data.clientes);
            return Column(
              children: [
                _summary(_summaryFor(clientes)),
                const SizedBox(height: 20),
                _chart(clientes),
                const SizedBox(height: 20),
                _table(clientes, total: data.clientes.length),
              ],
            );
          },
        ),
      ],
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
            if (date == null) return;
            setState(
              () => _filtros = _filtros.copyWith(
                desde: date.isAfter(_filtros.hasta) ? _filtros.hasta : date,
              ),
            );
          }),
          _dateButton('Hasta', _filtros.hasta, (date) {
            if (date == null) return;
            setState(
              () => _filtros = _filtros.copyWith(
                hasta: date.isBefore(_filtros.desde) ? _filtros.desde : date,
              ),
            );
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
          SizedBox(
            width: 170,
            child: DropdownButtonFormField<String>(
              key: ValueKey('granularidad-${_filtros.granularidad}'),
              initialValue: _filtros.granularidad,
              decoration: const InputDecoration(labelText: 'Desglose'),
              items: const [
                DropdownMenuItem(value: 'ANUAL', child: Text('Anual / meses')),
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
              onChanged: (value) => setState(
                () => _filtros = _filtros.copyWith(
                  granularidad: value ?? 'ANUAL',
                ),
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: () =>
                ref.invalidate(ventasRiesgoClientesProvider(_filtros)),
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

  Widget _intro(VentasRiesgoClientes data) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Detección temprana de riesgo',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Compara ${data.desde} a ${data.hasta} contra ${data.comparacionDesde} a ${data.comparacionHasta}. Se excluyen sucursales inactivas y movimientos de abono a crédito.',
          ),
          const SizedBox(height: 8),
          const Text(
            'CRÍTICO: sin compra o caída ≥50% · ALTO: caída 25–49% · MEDIO: caída 10–24% · CRECIMIENTO: aumento ≥20%.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _customFilters(int total) => Card(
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
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: _resetCustomFilters,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Limpiar'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Combina los criterios para priorizar clientes. Se muestran $_filteredCount de $total.',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _busquedaController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Buscar cliente o ID',
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Nombre o identificador',
                  ),
                ),
              ),
              _filterDropdown(
                label: 'Nivel de riesgo',
                value: _nivel,
                items: const [
                  'TODOS',
                  'CRITICO',
                  'ALTO',
                  'MEDIO',
                  'ESTABLE',
                  'RECUPERACION',
                  'CRECIMIENTO',
                ],
                onChanged: (value) => setState(() => _nivel = value),
              ),
              _filterDropdown(
                label: 'Estado de compra',
                value: _estadoCompra,
                items: const ['TODOS', 'SIN COMPRA', 'CON COMPRA', 'EN RIESGO'],
                onChanged: (value) => setState(() => _estadoCompra = value),
              ),
              _numberFilter(
                controller: _variacionMinController,
                label: 'Variación mínima %',
                hint: 'Ej. -25',
              ),
              _numberFilter(
                controller: _diasMinController,
                label: 'Días sin compra desde',
                hint: 'Ej. 30',
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _filterDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) => SizedBox(
    width: 190,
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: items
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    ),
  );

  Widget _numberFilter({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) => SizedBox(
    width: 190,
    child: TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label, hintText: hint),
    ),
  );

  List<VentasRiesgoCliente> _applyFilters(List<VentasRiesgoCliente> rows) {
    final query = _busquedaController.text.trim().toLowerCase();
    final minVariation = double.tryParse(
      _variacionMinController.text.trim().replaceAll(',', '.'),
    );
    final minDays = int.tryParse(_diasMinController.text.trim());
    return rows
        .where((row) {
          final matchesQuery =
              query.isEmpty ||
              row.cliente.toLowerCase().contains(query) ||
              (row.idc?.toLowerCase().contains(query) ?? false);
          final matchesLevel = _nivel == 'TODOS' || row.nivel == _nivel;
          final sinCompra = row.actual <= 0 || row.diasSinCompra == null;
          final matchesState = switch (_estadoCompra) {
            'SIN COMPRA' => sinCompra,
            'CON COMPRA' => !sinCompra,
            'EN RIESGO' => row.perdida > 0,
            _ => true,
          };
          final matchesVariation =
              minVariation == null || row.variacion >= minVariation;
          final matchesDays =
              minDays == null ||
              (row.diasSinCompra != null && row.diasSinCompra! >= minDays);
          return matchesQuery &&
              matchesLevel &&
              matchesState &&
              matchesVariation &&
              matchesDays;
        })
        .toList(growable: false);
  }

  int get _filteredCount {
    final async = ref.read(ventasRiesgoClientesProvider(_filtros));
    return async.maybeWhen(
      data: (data) => _applyFilters(data.clientes).length,
      orElse: () => 0,
    );
  }

  VentasRiesgoResumen _summaryFor(List<VentasRiesgoCliente> rows) {
    return VentasRiesgoResumen(
      total: rows.length,
      criticos: rows.where((row) => row.nivel == 'CRITICO').length,
      altos: rows.where((row) => row.nivel == 'ALTO').length,
      medios: rows.where((row) => row.nivel == 'MEDIO').length,
      crecimiento: rows
          .where(
            (row) => row.nivel == 'CRECIMIENTO' || row.nivel == 'RECUPERACION',
          )
          .length,
      ventaEnRiesgo: rows.fold(0, (sum, row) => sum + row.perdida),
      clientesSinCompra: rows.where((row) => row.actual <= 0).length,
    );
  }

  void _resetCustomFilters() {
    _busquedaController.clear();
    _variacionMinController.clear();
    _diasMinController.clear();
    setState(() {
      _nivel = 'TODOS';
      _estadoCompra = 'TODOS';
    });
  }

  Widget _summary(VentasRiesgoResumen s) => Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      _metric(
        'Clientes analizados',
        formatVentasNumber(s.total, decimals: 0),
        Icons.people_alt_outlined,
      ),
      _metric(
        'Críticos',
        formatVentasNumber(s.criticos, decimals: 0),
        Icons.warning_amber_rounded,
        color: const Color(0xffb42318),
      ),
      _metric(
        'Alto riesgo',
        formatVentasNumber(s.altos, decimals: 0),
        Icons.trending_down,
        color: const Color(0xffd97706),
      ),
      _metric(
        'Sin compra',
        formatVentasNumber(s.clientesSinCompra, decimals: 0),
        Icons.person_off_outlined,
        color: const Color(0xff7f1d1d),
      ),
      _metric(
        'Venta estimada en riesgo',
        _money(s.ventaEnRiesgo),
        Icons.attach_money,
        color: const Color(0xffb42318),
      ),
      _metric(
        'Crecimiento/recuperación',
        formatVentasNumber(s.crecimiento, decimals: 0),
        Icons.trending_up,
        color: const Color(0xff15803d),
      ),
    ],
  );

  Widget _metric(String label, String value, IconData icon, {Color? color}) =>
      SizedBox(
        width: 205,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: color ?? AppColors.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: color ?? AppColors.navy,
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

  Widget _chart(List<VentasRiesgoCliente> clientes) {
    final rows = clientes
        .where((row) => row.perdida > 0)
        .take(12)
        .toList(growable: false);
    if (rows.isEmpty) return const SizedBox.shrink();
    final maxY = rows.map((row) => row.perdida).fold<double>(0, math.max);
    final groups = [
      for (var i = 0; i < rows.length; i++)
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: rows[i].perdida,
              color: const Color(0xffb42318),
              width: 26,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mayor pérdida estimada por cliente',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Scrollbar(
              controller: _chartController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _chartController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(760, rows.length * 115).toDouble(),
                  height: 300,
                  child: BarChart(
                    BarChartData(
                      maxY: maxY == 0 ? 1 : maxY * 1.2,
                      barGroups: groups,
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
                              final label = rows[i].cliente.length > 12
                                  ? '${rows[i].cliente.substring(0, 12)}…'
                                  : rows[i].cliente;
                              return SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  label,
                                  style: const TextStyle(fontSize: 9),
                                ),
                              );
                            },
                          ),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 58,
                          ),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          maxContentWidth: 260,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final cliente =
                                groupIndex >= 0 && groupIndex < rows.length
                                ? rows[groupIndex].cliente
                                : 'Cliente';
                            return BarTooltipItem(
                              '$cliente\nPérdida estimada\n${_money(rod.toY)}',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          },
                        ),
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

  Widget _table(List<VentasRiesgoCliente> clientes, {required int total}) {
    if (clientes.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No hay clientes que coincidan con los filtros.'),
        ),
      );
    }
    const levelWidth = 125.0;
    const clientWidth = 330.0;
    const branchWidth = 120.0;
    const amountWidth = 145.0;
    const variationWidth = 120.0;
    const daysWidth = 150.0;
    const lastPurchaseWidth = 145.0;
    const reasonWidth = 300.0;
    final matrixWidth =
        levelWidth +
        clientWidth +
        branchWidth +
        (amountWidth * 4) +
        variationWidth +
        daysWidth +
        lastPurchaseWidth +
        reasonWidth;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          height: 560,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  'Haz clic en un cliente para abrir su análisis individual.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      ...ScrollConfiguration.of(context).dragDevices,
                      PointerDeviceKind.mouse,
                    },
                  ),
                  child: Scrollbar(
                    controller: _matrixHorizontalController,
                    thumbVisibility: true,
                    trackVisibility: true,
                    scrollbarOrientation: ScrollbarOrientation.top,
                    notificationPredicate: (notification) =>
                        notification.metrics.axis == Axis.horizontal,
                    child: SingleChildScrollView(
                      controller: _matrixHorizontalController,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(top: 14, bottom: 14),
                      child: SizedBox(
                        width: matrixWidth,
                        height: 532,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _matrixRow(
                              background: const Color(0xffe7edf5),
                              cells: [
                                _matrixCell('NIVEL', levelWidth, bold: true),
                                _matrixCell('CLIENTE', clientWidth, bold: true),
                                _matrixCell(
                                  'SUCURSAL',
                                  branchWidth,
                                  bold: true,
                                ),
                                _matrixCell('ACTUAL', amountWidth, bold: true),
                                _matrixCell(
                                  'COMPARACIÓN',
                                  amountWidth,
                                  bold: true,
                                ),
                                _matrixCell(
                                  'AÑO ANTERIOR',
                                  amountWidth,
                                  bold: true,
                                ),
                                _matrixCell(
                                  'VARIACIÓN',
                                  variationWidth,
                                  bold: true,
                                ),
                                _matrixCell('PÉRDIDA', amountWidth, bold: true),
                                _matrixCell(
                                  'DÍAS SIN COMPRA',
                                  daysWidth,
                                  bold: true,
                                ),
                                _matrixCell(
                                  'ÚLTIMA COMPRA',
                                  lastPurchaseWidth,
                                  bold: true,
                                ),
                                _matrixCell('MOTIVO', reasonWidth, bold: true),
                              ],
                            ),
                            Expanded(
                              child: Scrollbar(
                                controller: _matrixVerticalController,
                                thumbVisibility: true,
                                trackVisibility: true,
                                child: ListView.builder(
                                  controller: _matrixVerticalController,
                                  itemCount: clientes.length + 1,
                                  itemExtent: 56,
                                  itemBuilder: (context, index) {
                                    if (index == clientes.length) {
                                      return _matrixRow(
                                        background: const Color(0xffd9e4f2),
                                        cells: [
                                          _matrixCell('', levelWidth),
                                          _matrixCell(
                                            'TOTAL VISIBLE',
                                            clientWidth,
                                            bold: true,
                                          ),
                                          _matrixCell('', branchWidth),
                                          _matrixCell(
                                            _money(
                                              clientes.fold<double>(
                                                0,
                                                (sum, row) => sum + row.actual,
                                              ),
                                            ),
                                            amountWidth,
                                            bold: true,
                                          ),
                                          _matrixCell(
                                            _money(
                                              clientes.fold<double>(
                                                0,
                                                (sum, row) =>
                                                    sum + row.anterior,
                                              ),
                                            ),
                                            amountWidth,
                                            bold: true,
                                          ),
                                          _matrixCell('', amountWidth),
                                          _matrixCell('', variationWidth),
                                          _matrixCell(
                                            _money(
                                              clientes.fold<double>(
                                                0,
                                                (sum, row) => sum + row.perdida,
                                              ),
                                            ),
                                            amountWidth,
                                            bold: true,
                                          ),
                                          _matrixCell('', daysWidth),
                                          _matrixCell('', lastPurchaseWidth),
                                          _matrixCell('', reasonWidth),
                                        ],
                                      );
                                    }
                                    final row = clientes[index];
                                    return _matrixRow(
                                      background: index.isEven
                                          ? null
                                          : const Color(0xfff7f9fc),
                                      onTap: () => _openClientAnalysis(row),
                                      cells: [
                                        _matrixCell(
                                          row.nivel,
                                          levelWidth,
                                          bold: true,
                                          color: _levelColor(row.nivel),
                                        ),
                                        _matrixCell(
                                          '${row.cliente} · ID: ${row.idc ?? '—'}',
                                          clientWidth,
                                        ),
                                        _matrixCell(
                                          row.suc ?? '—',
                                          branchWidth,
                                        ),
                                        _matrixCell(
                                          _money(row.actual),
                                          amountWidth,
                                        ),
                                        _matrixCell(
                                          _money(row.anterior),
                                          amountWidth,
                                        ),
                                        _matrixCell(
                                          _money(row.anioAnterior),
                                          amountWidth,
                                        ),
                                        _matrixCell(
                                          '${row.variacion.toStringAsFixed(1)}%',
                                          variationWidth,
                                          color: row.variacion < 0
                                              ? const Color(0xffb42318)
                                              : const Color(0xff15803d),
                                        ),
                                        _matrixCell(
                                          _money(row.perdida),
                                          amountWidth,
                                        ),
                                        _matrixCell(
                                          row.diasSinCompra?.toString() ?? '—',
                                          daysWidth,
                                        ),
                                        _matrixCell(
                                          row.ultimaCompra ?? '—',
                                          lastPurchaseWidth,
                                        ),
                                        _matrixCell(row.motivo, reasonWidth),
                                      ],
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _matrixRow({
    required List<Widget> cells,
    Color? background,
    VoidCallback? onTap,
  }) {
    final row = Container(
      height: 56,
      decoration: BoxDecoration(
        color: background,
        border: const Border(bottom: BorderSide(color: Color(0xffd5dfeb))),
      ),
      child: Row(children: cells),
    );
    if (onTap == null) return row;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        hoverColor: const Color(0xffeaf2fb),
        child: row,
      ),
    );
  }

  void _openClientAnalysis(VentasRiesgoCliente row) {
    final id = row.idc?.trim() ?? '';
    if (id.isEmpty) return;
    final query = <String, String>{
      'cliente': row.cliente,
      'desde': _formatDate(_filtros.desde),
      'hasta': _formatDate(_filtros.hasta),
      'granularidad': _filtros.granularidad,
      if (_filtros.suc.isNotEmpty) 'suc': _filtros.suc,
    };
    context.push(
      Uri(
        path: '/modulos/ventas/clientes/analisis/$id',
        queryParameters: query,
      ).toString(),
    );
  }

  Widget _matrixCell(
    String value,
    double width, {
    bool bold = false,
    Color? color,
  }) => SizedBox(
    width: width,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : null,
            color: color,
          ),
        ),
      ),
    ),
  );

  Color _levelColor(String nivel) => nivel == 'CRITICO'
      ? const Color(0xffb42318)
      : nivel == 'ALTO'
      ? const Color(0xffd97706)
      : nivel == 'MEDIO'
      ? const Color(0xffca8a04)
      : (nivel == 'CRECIMIENTO' || nivel == 'RECUPERACION')
      ? const Color(0xff15803d)
      : AppColors.navy;

  String _formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  String _money(double value) => formatVentasMoney(value);
}
