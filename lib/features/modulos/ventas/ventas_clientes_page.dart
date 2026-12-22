import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:ioe_app/core/excel_exporter.dart';
import 'package:printing/printing.dart';
import 'package:fl_chart/fl_chart.dart';

import 'ventas_models.dart';
import 'ventas_formatters.dart';
import 'ventas_providers.dart';
import 'ventas_skeleton.dart';
import 'ventas_local_filter_panel.dart';

class VentasClientesPage extends ConsumerStatefulWidget {
  const VentasClientesPage({super.key});

  @override
  ConsumerState<VentasClientesPage> createState() => _VentasClientesPageState();
}

class _VentasClientesPageState extends ConsumerState<VentasClientesPage> {
  late VentasFiltros _filtros;
  final ScrollController _horizontalController = ScrollController();
  final ScrollController _comparisonChartController = ScrollController();
  final ScrollController _verticalController = ScrollController();
  final TextEditingController _clienteController = TextEditingController();
  final TextEditingController _matrizBusquedaController =
      TextEditingController();
  String _periodoDesde = '';
  String _periodoHasta = '';
  Set<int> _mesesIncluidos = {for (int month = 1; month <= 12; month++) month};
  bool _exporting = false;
  double _exportProgress = 0;
  String _exportStage = '';

  @override
  void dispose() {
    _horizontalController.dispose();
    _comparisonChartController.dispose();
    _verticalController.dispose();
    _clienteController.dispose();
    _matrizBusquedaController.dispose();
    super.dispose();
  }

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
  Widget build(BuildContext context) {
    final matrizAsync = ref.watch(ventasMatrizProvider(_filtros));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/modulos/ventas'),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Ventas por cliente'),
      ),
      body: Container(
        color: const Color(0xfff4f7fb),
        child: matrizAsync.when(
          loading: () => const VentasSkeleton(matriz: true),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('No se pudo consultar la matriz: $error'),
            ),
          ),
          data: _buildBody,
        ),
      ),
    );
  }

  Widget _buildBody(VentasMatriz matriz) {
    final visibleMatriz = _filtrarMatriz(matriz);
    final total = visibleMatriz.filas.fold<double>(
      0,
      (sum, row) => sum + row.total,
    );
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(ventasMatrizProvider(_filtros));
        await ref.read(ventasMatrizProvider(_filtros).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _buildFilters(matriz),
          const SizedBox(height: 14),
          VentasLocalFilterPanel(
            title: 'Filtrar matriz',
            description:
                'Busca por cliente o identificador sin recargar la consulta.',
            visible: visibleMatriz.filas.length,
            total: matriz.filas.length,
            searchController: _matrizBusquedaController,
            searchLabel: 'Buscar cliente o ID',
            searchHint: 'Nombre o identificador',
            onSearch: (_) => setState(() {}),
            onClear: () {
              _matrizBusquedaController.clear();
              setState(() {});
            },
          ),
          const SizedBox(height: 14),
          const Text(
            'Indicadores principales',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _SummaryCard(
                title: 'Clientes',
                value: '${visibleMatriz.filas.length}',
              ),
              const SizedBox(width: 10),
              _SummaryCard(title: 'Total acumulado', value: _money(total)),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Comparativa de periodos',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _buildPeriodComparison(visibleMatriz),
          const SizedBox(height: 14),
          const Text(
            'Matriz de ventas',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _buildMatrix(visibleMatriz),
        ],
      ),
    );
  }

  VentasMatriz _filtrarMatriz(VentasMatriz matriz) {
    final query = _matrizBusquedaController.text.trim().toLowerCase();
    if (query.isEmpty) return matriz;
    return VentasMatriz(
      columnas: matriz.columnas,
      filas: matriz.filas
          .where(
            (row) =>
                row.cliente.toLowerCase().contains(query) ||
                (row.idc?.toLowerCase().contains(query) ?? false),
          )
          .toList(growable: false),
    );
  }

  Widget _buildFilters(VentasMatriz matriz) {
    final sucursales = <String>[
      '',
      ...?ref.watch(ventasSucursalesProvider).valueOrNull,
    ];
    final years = List<int>.generate(6, (index) => DateTime.now().year - index);
    final comparisonOptions = <String>[
      '',
      ...years.skip(1).map((year) => '$year,${year + 1}'),
    ];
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
                _quickButton(
                  'Año actual',
                  _isQuickSelected('year'),
                  _setCurrentYear,
                ),
                _quickButton(
                  'Mes actual',
                  _isQuickSelected('month'),
                  _setCurrentMonth,
                ),
                _quickButton(
                  'Mes anterior',
                  _isQuickSelected('previous'),
                  _setPreviousMonth,
                ),
                _quickButton(
                  'Semana actual',
                  _isQuickSelected('week'),
                  _setCurrentWeek,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _dateButton('Desde', _filtros.desde, (value) {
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
                _dateButton('Hasta', _filtros.hasta, (value) {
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
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _filtros.granularidad,
                    decoration: const InputDecoration(
                      labelText: 'Desglose',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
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
                    onChanged: (value) => setState(
                      () => _filtros = _filtros.copyWith(
                        granularidad: value ?? 'ANUAL',
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 145,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: sucursales.contains(_filtros.suc)
                        ? _filtros.suc
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'Sucursal',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: sucursales
                        .map(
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
                        )
                        .toList(growable: false),
                    onChanged: (value) => setState(
                      () => _filtros = _filtros.copyWith(suc: value ?? ''),
                    ),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: TextFormField(
                    controller: _clienteController,
                    decoration: const InputDecoration(
                      labelText: 'Cliente',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue:
                        comparisonOptions.contains(_filtros.compararAnios)
                        ? _filtros.compararAnios
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'Comparar años',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: comparisonOptions
                        .map(
                          (years) => DropdownMenuItem(
                            value: years,
                            child: Text(
                              years.isEmpty ? 'Sin comparación' : years,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) => setState(() {
                      _periodoDesde = '';
                      _periodoHasta = '';
                      _filtros = _filtros.copyWith(
                        compararAnios: value ?? '',
                        periodos: '',
                        granularidad: 'ANUAL',
                      );
                    }),
                  ),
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
                  onPressed: () => setState(() {
                    final usarPeriodosExactos =
                        _filtros.granularidad == 'ANUAL';
                    final periodoDesde = _monthStart(_periodoDesde);
                    final periodoHasta = _monthEnd(_periodoHasta);
                    _filtros = _filtros.copyWith(
                      desde: usarPeriodosExactos || periodoDesde == null
                          ? null
                          : periodoDesde,
                      hasta: usarPeriodosExactos || periodoHasta == null
                          ? null
                          : periodoHasta,
                      cliente: _clienteController.text.trim(),
                      compararAnios: '',
                      periodos: usarPeriodosExactos ? _buildPeriodos() : '',
                      excluirMeses: _excludedMonths(),
                    );
                  }),
                  icon: const Icon(Icons.search),
                  label: const Text('Consultar'),
                ),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _exportPdf(matriz),
                  icon: _exporting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            value: _exportProgress > 0 ? _exportProgress : null,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.download),
                  label: Text(_exporting ? _exportStage : 'Exportar PDF'),
                ),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _exportExcel(matriz),
                  icon: const Icon(Icons.table_view),
                  label: const Text('Exportar Excel'),
                ),
                OutlinedButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.clear_all),
                  label: const Text('Limpiar filtros'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _activeFilters(),
          ],
        ),
      ),
    );
  }

  Widget _activeFilters() {
    final labels = <String>[
      'Periodo: ${_formatDate(_filtros.desde)} a ${_formatDate(_filtros.hasta)}',
      'Desglose: ${_granularityLabel(_filtros.granularidad)}',
      if (_filtros.suc.isNotEmpty)
        'Sucursal: ${_filtros.suc}'
      else
        'Sucursal: Todas',
      if (_filtros.cliente.isNotEmpty) 'Cliente: ${_filtros.cliente}',
      if (_filtros.periodos.isNotEmpty)
        'Periodos: ${_periodLabel(_periodoDesde)} a ${_periodLabel(_periodoHasta)}',
      if (_filtros.excluirMeses.isNotEmpty)
        'Meses excluidos: ${_filtros.excluirMeses}',
      if (_filtros.compararAnios.isNotEmpty)
        'Comparación: ${_filtros.compararAnios}'
      else
        'Comparación: Sin comparación',
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: labels
          .map(
            (label) => Chip(
              avatar: const Icon(Icons.filter_alt_outlined, size: 16),
              label: Text(label),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _buildPeriodComparison(VentasMatriz matriz) {
    if (matriz.columnas.isEmpty || matriz.filas.isEmpty) {
      return const SizedBox.shrink();
    }
    final totals = [
      for (final column in matriz.columnas)
        matriz.filas.fold<double>(
          0,
          (sum, row) => sum + (row.valores[column.key] ?? 0),
        ),
    ];
    final maxValue = totals.fold<double>(
      0,
      (max, value) => value > max ? value : max,
    );
    final chartWidth = math.max(900.0, matriz.columnas.length * 110.0);
    final first = totals.first;
    final last = totals.last;
    final growth = first == 0 ? null : ((last - first) / first) * 100;
    final positive = (growth ?? 0) >= 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Variación del primer al último periodo',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
                if (growth != null)
                  Text(
                    '${positive ? '+' : ''}${growth.toStringAsFixed(2)}% · ${matriz.columnas.first.label} → ${matriz.columnas.last.label}',
                    style: TextStyle(
                      color: positive
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _filtros.suc.isEmpty
                  ? 'Todas las sucursales'
                  : 'Sucursal: ${_filtros.suc}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Inicio: ${_money(first)} · Final: ${_money(last)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Scrollbar(
              controller: _comparisonChartController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _comparisonChartController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: chartWidth,
                  height: 280,
                  child: BarChart(
                    BarChartData(
                      maxY: maxValue <= 0 ? 1 : maxValue * 1.15,
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          maxContentWidth: 220,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final period =
                                groupIndex >= 0 &&
                                    groupIndex < matriz.columnas.length
                                ? matriz.columnas[groupIndex].label
                                : 'Periodo';
                            return BarTooltipItem(
                              '${_money(rod.toY)}\n$period',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          },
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
                            reservedSize: 64,
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final index = value.round();
                              if (index < 0 ||
                                  index >= matriz.columnas.length) {
                                return const SizedBox.shrink();
                              }
                              return SideTitleWidget(
                                meta: meta,
                                child: SizedBox(
                                  width: 96,
                                  child: Text(
                                    matriz.columnas[index].label,
                                    style: const TextStyle(fontSize: 10),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var index = 0; index < totals.length; index++)
                          BarChartGroupData(
                            x: index,
                            barRods: [
                              BarChartRodData(
                                toY: totals[index],
                                width: matriz.columnas.length > 12 ? 10 : 18,
                                color: const Color(0xff0b1b33),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ],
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
  }

  Future<void> _exportPdf(VentasMatriz matriz) async {
    if (matriz.filas.isEmpty) return;
    setState(() {
      _exporting = true;
      _exportProgress = 0;
      _exportStage = 'Preparando';
    });
    try {
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      final filename = 'ventas_clientes_${_formatDate(DateTime.now())}.pdf';
      setState(() => _exportStage = 'Generando PDF en servidor');
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!mounted) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportPdf(
            tipo: 'clientes',
            filtros: _filtros,
            onReceiveProgress: (received, total) {
              if (mounted) {
                setState(() {
                  _exportProgress = total > 0
                      ? .55 + (.35 * received / total)
                      : .65;
                  _exportStage = 'Recibiendo PDF del servidor';
                });
              }
            },
          );
      if (!mounted) return;
      final permission = ref.read(ventasCrudPermissionProvider);
      if (permission.isLoading ||
          permission.hasError ||
          permission.asData?.value.canRead != true) {
        return;
      }
      await Printing.sharePdf(bytes: bytes, filename: filename);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF generado: $filename')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo exportar: $error')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel(VentasMatriz matriz) async {
    setState(() => _exporting = true);
    try {
      final filename = 'ventas_clientes_${_formatDate(DateTime.now())}.xlsx';
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!mounted) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportExcel(tipo: 'clientes', filtros: _filtros);
      if (!mounted) return;
      final permission = ref.read(ventasCrudPermissionProvider);
      if (permission.isLoading ||
          permission.hasError ||
          permission.asData?.value.canRead != true) {
        return;
      }
      final saved = await getExcelExporter().save(bytes, filename);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved ? 'Excel generado: $filename' : 'Exportación cancelada.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo exportar: $error')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _granularityLabel(String value) => switch (value) {
    'MENSUAL' => 'Mensual / días',
    'SEMANAL' => 'Semanal / días',
    'DIARIO' => 'Diario',
    _ => 'Anual / meses',
  };

  Widget _periodDropdown(
    String label,
    String value,
    ValueChanged<String?> onChanged,
  ) {
    final options = ['', ..._periodOptions()];
    return SizedBox(
      width: 185,
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: options.contains(value) ? value : '',
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        items: options
            .map(
              (item) => DropdownMenuItem(
                value: item,
                child: Text(
                  item.isEmpty ? 'Seleccionar' : _periodLabel(item),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(growable: false),
        onChanged: onChanged,
      ),
    );
  }

  List<String> _periodOptions() {
    final now = DateTime.now();
    return [
      for (int year = now.year - 6; year <= now.year; year++)
        for (int month = 1; month <= 12; month++)
          '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}',
    ];
  }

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

  String _buildPeriodos() {
    if (_periodoDesde.isEmpty || _periodoHasta.isEmpty) return '';
    var cursor = DateTime(
      int.parse(_periodoDesde.substring(0, 4)),
      int.parse(_periodoDesde.substring(5)),
    );
    final end = DateTime(
      int.parse(_periodoHasta.substring(0, 4)),
      int.parse(_periodoHasta.substring(5)),
    );
    if (cursor.isAfter(end)) return '';
    final values = <String>[];
    while (!cursor.isAfter(end)) {
      values.add(
        '${cursor.year.toString().padLeft(4, '0')}-${cursor.month.toString().padLeft(2, '0')}',
      );
      cursor = DateTime(cursor.year, cursor.month + 1);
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
    for (int month = 1; month <= 12; month++)
      if (!_mesesIncluidos.contains(month)) month,
  ].join(',');

  Widget _monthSelector() => OutlinedButton.icon(
    onPressed: () async {
      final selected = {..._mesesIncluidos};
      await showDialog<void>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, dialogSetState) => AlertDialog(
            title: const Text('Meses incluidos'),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (int month = 1; month <= 12; month++)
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
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  setState(() => _mesesIncluidos = selected);
                  Navigator.pop(context);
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

  void _clearFilters() {
    final now = DateTime.now();
    _clienteController.clear();
    setState(() {
      _periodoDesde = '';
      _periodoHasta = '';
      _mesesIncluidos = {for (int month = 1; month <= 12; month++) month};
      _filtros = VentasFiltros(
        desde: DateTime(now.year, 1, 1),
        hasta: DateTime(now.year, now.month, now.day),
      );
    });
  }

  Widget _quickButton(String label, bool selected, VoidCallback onPressed) =>
      OutlinedButton(
        onPressed: onPressed,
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

  bool _isQuickSelected(String type) {
    final now = DateTime.now();
    bool same(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    if (type == 'year') {
      return _filtros.granularidad == 'ANUAL' &&
          same(_filtros.desde, DateTime(now.year, 1, 1)) &&
          same(_filtros.hasta, DateTime(now.year, now.month, now.day));
    }
    if (type == 'month') {
      return _filtros.granularidad == 'MENSUAL' &&
          same(_filtros.desde, DateTime(now.year, now.month, 1)) &&
          same(_filtros.hasta, DateTime(now.year, now.month, now.day));
    }
    if (type == 'previous') {
      final month = DateTime(now.year, now.month - 1, 1);
      return _filtros.granularidad == 'MENSUAL' &&
          same(_filtros.desde, month) &&
          same(_filtros.hasta, DateTime(month.year, month.month + 1, 0));
    }
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return _filtros.granularidad == 'SEMANAL' &&
        same(_filtros.desde, DateTime(monday.year, monday.month, monday.day)) &&
        same(
          _filtros.hasta,
          DateTime(monday.year, monday.month, monday.day + 6),
        );
  }

  Widget _buildMatrix(VentasMatriz matriz) {
    if (matriz.filas.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No hay ventas para los filtros seleccionados.'),
        ),
      );
    }
    final totals = <String, double>{};
    for (final column in matriz.columnas) {
      totals[column.key] = matriz.filas.fold<double>(
        0,
        (sum, row) => sum + (row.valores[column.key] ?? 0),
      );
    }
    final grandTotal = totals.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );
    const idWidth = 140.0;
    const clientWidth = 320.0;
    const branchWidth = 130.0;
    const periodWidth = 145.0;
    const totalWidth = 155.0;
    final tableWidth =
        idWidth +
        clientWidth +
        branchWidth +
        totalWidth +
        (matriz.columnas.length * periodWidth);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          height: 560,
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
              notificationPredicate: (notification) =>
                  notification.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _horizontalController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 14, bottom: 14),
                child: SizedBox(
                  width: tableWidth,
                  height: 532,
                  child: Column(
                    children: [
                      _matrixRow(
                        background: const Color(0xffe7edf5),
                        cells: [
                          _matrixCell('CLIEN ID', idWidth, bold: true),
                          _matrixCell('CLIENTE', clientWidth, bold: true),
                          _matrixCell('SUCURSAL', branchWidth, bold: true),
                          ...matriz.columnas.map(
                            (column) => _matrixCell(
                              column.label,
                              periodWidth,
                              bold: true,
                            ),
                          ),
                          _matrixCell('TOTAL', totalWidth, bold: true),
                        ],
                      ),
                      Expanded(
                        child: Scrollbar(
                          controller: _verticalController,
                          thumbVisibility: true,
                          trackVisibility: true,
                          child: ListView.builder(
                            controller: _verticalController,
                            itemCount: matriz.filas.length + 1,
                            itemExtent: 56,
                            itemBuilder: (context, index) {
                              if (index == matriz.filas.length) {
                                return _matrixRow(
                                  background: const Color(0xffd9e4f2),
                                  cells: [
                                    _matrixCell('', idWidth),
                                    _matrixCell(
                                      'TOTAL MES',
                                      clientWidth,
                                      bold: true,
                                    ),
                                    _matrixCell('', branchWidth),
                                    ...matriz.columnas.map(
                                      (column) => _matrixCell(
                                        _money(totals[column.key] ?? 0),
                                        periodWidth,
                                        bold: true,
                                      ),
                                    ),
                                    _matrixCell(
                                      _money(grandTotal),
                                      totalWidth,
                                      bold: true,
                                    ),
                                  ],
                                );
                              }
                              final row = matriz.filas[index];
                              return _matrixRow(
                                onTap: row.idc == null || row.idc!.isEmpty
                                    ? null
                                    : () => _openClientAnalysis(row),
                                cells: [
                                  _matrixCell(
                                    row.idc ?? '',
                                    idWidth,
                                    bold: true,
                                  ),
                                  _matrixCell(
                                    row.cliente,
                                    clientWidth,
                                    bold: true,
                                    trailingIcon: Icons.bar_chart,
                                  ),
                                  _matrixCell(row.suc ?? '', branchWidth),
                                  ...matriz.columnas.map(
                                    (column) => _matrixCell(
                                      _money(row.valores[column.key] ?? 0),
                                      periodWidth,
                                    ),
                                  ),
                                  _matrixCell(_money(row.total), totalWidth),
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
      ),
    );
  }

  Widget _matrixRow({
    required List<Widget> cells,
    Color? background,
    VoidCallback? onTap,
  }) {
    final row = Container(
      decoration: BoxDecoration(
        color: background,
        border: const Border(bottom: BorderSide(color: Color(0xffd5dfeb))),
      ),
      child: Row(children: cells),
    );
    return onTap == null
        ? row
        : MouseRegion(
            cursor: SystemMouseCursors.click,
            child: InkWell(
              onTap: onTap,
              hoverColor: const Color(0xffeaf2fb),
              child: row,
            ),
          );
  }

  void _openClientAnalysis(VentasMatrizFila row) {
    final id = row.idc?.trim() ?? '';
    if (id.isEmpty) return;
    final query = <String, String>{
      'cliente': row.cliente,
      'desde': _formatDate(_filtros.desde),
      'hasta': _formatDate(_filtros.hasta),
      'granularidad': _filtros.granularidad,
      if (_filtros.suc.isNotEmpty) 'suc': _filtros.suc,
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

  Widget _matrixCell(
    String value,
    double width, {
    bool bold = false,
    IconData? trailingIcon,
  }) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bold
                      ? const TextStyle(fontWeight: FontWeight.bold)
                      : null,
                ),
              ),
              if (trailingIcon != null)
                Icon(trailingIcon, size: 16, color: const Color(0xff365d86)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateButton(
    String label,
    DateTime date,
    ValueChanged<DateTime?> onSelected,
  ) => OutlinedButton.icon(
    onPressed: () async {
      final value = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      onSelected(value);
    },
    icon: const Icon(Icons.calendar_month),
    label: Text('$label: ${_formatDate(date)}'),
  );

  void _setCurrentYear() {
    final now = DateTime.now();
    setState(() {
      _periodoDesde = '';
      _periodoHasta = '';
      _mesesIncluidos = {for (int month = 1; month <= 12; month++) month};
      _filtros = _filtros.copyWith(
        desde: DateTime(now.year, 1, 1),
        hasta: DateTime(now.year, now.month, now.day),
        granularidad: 'ANUAL',
        compararAnios: '',
        periodos: '',
        excluirMeses: '',
      );
    });
  }

  void _setCurrentMonth() {
    final now = DateTime.now();
    setState(() {
      _periodoDesde = '';
      _periodoHasta = '';
      _mesesIncluidos = {for (int month = 1; month <= 12; month++) month};
      _filtros = _filtros.copyWith(
        desde: DateTime(now.year, now.month, 1),
        hasta: DateTime(now.year, now.month, now.day),
        granularidad: 'MENSUAL',
        compararAnios: '',
        periodos: '',
        excluirMeses: '',
      );
    });
  }

  void _setPreviousMonth() {
    final now = DateTime.now();
    final month = DateTime(now.year, now.month - 1, 1);
    setState(() {
      _periodoDesde = '';
      _periodoHasta = '';
      _mesesIncluidos = {for (int month = 1; month <= 12; month++) month};
      _filtros = _filtros.copyWith(
        desde: month,
        hasta: DateTime(month.year, month.month + 1, 0),
        granularidad: 'MENSUAL',
        compararAnios: '',
        periodos: '',
        excluirMeses: '',
      );
    });
  }

  void _setCurrentWeek() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    setState(() {
      _periodoDesde = '';
      _periodoHasta = '';
      _mesesIncluidos = {for (int month = 1; month <= 12; month++) month};
      _filtros = _filtros.copyWith(
        desde: DateTime(monday.year, monday.month, monday.day),
        hasta: DateTime(monday.year, monday.month, monday.day + 6),
        granularidad: 'SEMANAL',
        compararAnios: '',
        periodos: '',
        excluirMeses: '',
      );
    });
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _money(double value) => formatVentasMoney(value);
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            const SizedBox(height: 5),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    ),
  );
}
