import 'dart:math' as math;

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

class VentasClienteAnalisisPage extends ConsumerStatefulWidget {
  const VentasClienteAnalisisPage({
    super.key,
    required this.clienteId,
    required this.cliente,
    required this.filtros,
  });

  final String clienteId;
  final String cliente;
  final VentasFiltros filtros;

  @override
  ConsumerState<VentasClienteAnalisisPage> createState() =>
      _VentasClienteAnalisisPageState();
}

class _VentasClienteAnalisisPageState
    extends ConsumerState<VentasClienteAnalisisPage> {
  final _horizontalController = ScrollController();
  final _histogramController = ScrollController();
  final _trendChartController = ScrollController();
  final _clientSearchController = TextEditingController();
  late String _activeClienteId;
  late String _activeCliente;
  List<VentasClienteOpcion> _clientOptions = const [];
  bool _showClientSearch = false;
  bool _clientSearchLoading = false;
  bool _clientSearchDone = false;
  int _clientSearchRequest = 0;

  @override
  void initState() {
    super.initState();
    _activeClienteId = widget.clienteId;
    _activeCliente = widget.cliente;
  }

  @override
  void didUpdateWidget(covariant VentasClienteAnalisisPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clienteId != widget.clienteId ||
        oldWidget.cliente != widget.cliente) {
      _activeClienteId = widget.clienteId;
      _activeCliente = widget.cliente;
    }
  }

  String get clienteId => _activeClienteId;
  String get cliente => _activeCliente;
  VentasFiltros get filtros => widget.filtros;

  @override
  void dispose() {
    _horizontalController.dispose();
    _histogramController.dispose();
    _trendChartController.dispose();
    _clientSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final consulta = filtros.copyWith(clienteId: clienteId, cliente: cliente);
    final matrizAsync = ref.watch(ventasMatrizProvider(consulta));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/modulos/ventas/clientes'),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Análisis gráfico de cliente'),
      ),
      body: Container(
        color: const Color(0xfff4f7fb),
        child: matrizAsync.when(
          loading: () => const VentasSkeleton(matriz: true),
          error: (error, _) =>
              Center(child: Text('No se pudo consultar el cliente: $error')),
          data: (matriz) => _body(context, matriz, consulta, ref),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    VentasMatriz matriz,
    VentasFiltros consulta,
    WidgetRef ref,
  ) {
    final total = matriz.filas.fold<double>(0, (sum, row) => sum + row.total);
    final row = matriz.filas.isEmpty ? null : matriz.filas.first;
    final values = [
      for (final column in matriz.columnas) row?.valores[column.key] ?? 0,
    ];
    final maxValue = values.fold<double>(
      0,
      (max, value) => value > max ? value : max,
    );
    final chartWidth = math.max(900.0, matriz.columnas.length * 110.0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text(
          'Cliente seleccionado',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cliente,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text('Cliente ID: $clienteId'),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _showClientSearch = !_showClientSearch;
                    if (!_showClientSearch) {
                      _clientSearchController.clear();
                      _clientOptions = const [];
                      _clientSearchDone = false;
                    }
                  }),
                  icon: const Icon(Icons.person_search),
                  label: const Text('Buscar otro cliente'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _exportPdf(context, ref, consulta),
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('Exportar PDF'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _exportExcel(context, ref, consulta),
                  icon: const Icon(Icons.table_view),
                  label: const Text('Exportar Excel'),
                ),
                if (_showClientSearch) ...[
                  const SizedBox(height: 12),
                  _clientSearchPanel(consulta),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip(
                      'Periodo: ${_date(consulta.desde)} a ${_date(consulta.hasta)}',
                    ),
                    _chip('Desglose: ${_granularity(consulta.granularidad)}'),
                    _chip(
                      'Sucursal: ${consulta.suc.isEmpty ? 'Todas' : consulta.suc}',
                    ),
                    if (consulta.compararAnios.isNotEmpty)
                      _chip('Comparación: ${consulta.compararAnios}'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Indicadores del cliente',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _summary(context, 'Venta neta', _money(total)),
            const SizedBox(width: 10),
            _summary(context, 'Periodos', '${matriz.columnas.length}'),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Tendencia y detalle de ventas',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Histograma de ventas del cliente · ${_granularity(consulta.granularidad).toLowerCase()}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pasa el cursor sobre una barra para ver el monto y el periodo.',
                ),
                const SizedBox(height: 12),
                if (matriz.columnas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No hay ventas para los filtros seleccionados.',
                    ),
                  )
                else
                  Scrollbar(
                    controller: _histogramController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _histogramController,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: chartWidth,
                        height: 320,
                        child: BarChart(
                          BarChartData(
                            maxY: maxValue <= 0 ? 1 : maxValue * 1.15,
                            gridData: const FlGridData(show: true),
                            borderData: FlBorderData(show: false),
                            barTouchData: BarTouchData(
                              touchTooltipData: BarTouchTooltipData(
                                fitInsideHorizontally: true,
                                fitInsideVertically: true,
                                maxContentWidth: 220,
                                getTooltipItem:
                                    (group, groupIndex, rod, rodIndex) {
                                      final period =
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
                              for (
                                var index = 0;
                                index < values.length;
                                index++
                              )
                                BarChartGroupData(
                                  x: index,
                                  barRods: [
                                    BarChartRodData(
                                      toY: values[index],
                                      width: matriz.columnas.length > 12
                                          ? 10
                                          : 22,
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
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tendencia de ventas del cliente · ${_granularity(consulta.granularidad).toLowerCase()}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'La línea muestra la evolución del monto por cada periodo.',
                ),
                const SizedBox(height: 12),
                if (matriz.columnas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No hay ventas para los filtros seleccionados.',
                    ),
                  )
                else
                  Scrollbar(
                    controller: _trendChartController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _trendChartController,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: chartWidth,
                        height: 320,
                        child: LineChart(
                          LineChartData(
                            minY: 0,
                            maxY: maxValue <= 0 ? 1 : maxValue * 1.15,
                            gridData: const FlGridData(show: true),
                            borderData: FlBorderData(show: false),
                            lineTouchData: LineTouchData(
                              enabled: true,
                              touchTooltipData: LineTouchTooltipData(
                                fitInsideHorizontally: true,
                                fitInsideVertically: true,
                                maxContentWidth: 220,
                                getTooltipItems: (spots) => spots
                                    .map((spot) {
                                      final index = spot.x.round();
                                      final period =
                                          index >= 0 &&
                                              index < matriz.columnas.length
                                          ? matriz.columnas[index].label
                                          : 'Periodo';
                                      return LineTooltipItem(
                                        '${_money(spot.y)}\\n$period',
                                        const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      );
                                    })
                                    .toList(growable: false),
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
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  for (
                                    var index = 0;
                                    index < values.length;
                                    index++
                                  )
                                    FlSpot(index.toDouble(), values[index]),
                                ],
                                isCurved: true,
                                barWidth: 3,
                                color: const Color(0xff0b1b33),
                                dotData: FlDotData(show: values.length <= 31),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: const Color(
                                    0xff0b1b33,
                                  ).withValues(alpha: 0.10),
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
        ),
        const SizedBox(height: 14),
        _buildTable(context, matriz),
      ],
    );
  }

  Widget _buildTable(BuildContext context, VentasMatriz matriz) {
    final row = matriz.filas.isEmpty ? null : matriz.filas.first;
    if (row == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tabla de ventas del cliente',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            const Text(
              'Detalle por periodo con los mismos datos de la gráfica.',
            ),
            const SizedBox(height: 10),
            Scrollbar(
              controller: _horizontalController,
              thumbVisibility: true,
              trackVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.top,
              notificationPredicate: (notification) =>
                  notification.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _horizontalController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 14, bottom: 10),
                child: DataTable(
                  columns: [
                    const DataColumn(label: Text('CLIENTE')),
                    const DataColumn(label: Text('SUCURSAL')),
                    ...matriz.columnas.map(
                      (column) => DataColumn(label: Text(column.label)),
                    ),
                    const DataColumn(label: Text('TOTAL')),
                  ],
                  rows: [
                    DataRow(
                      cells: [
                        DataCell(Text(row.cliente)),
                        DataCell(Text(row.suc ?? 'Todas')),
                        ...matriz.columnas.map(
                          (column) => DataCell(
                            Text(_money(row.valores[column.key] ?? 0)),
                          ),
                        ),
                        DataCell(Text(_money(row.total))),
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
  }

  Widget _clientSearchPanel(VentasFiltros consulta) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xfff4f7fb),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xffcbd8e6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buscar otro cliente',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _clientSearchController,
                  decoration: const InputDecoration(
                    labelText: 'Código o nombre',
                    hintText: 'Escribe al menos 2 caracteres',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _searchClients(consulta),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _clientSearchLoading
                    ? null
                    : () => _searchClients(consulta),
                icon: const Icon(Icons.search),
                label: const Text('Buscar'),
              ),
            ],
          ),
          if (_clientSearchLoading) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
          if (!_clientSearchLoading &&
              _clientSearchDone &&
              _clientOptions.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('No se encontraron coincidencias.'),
            ),
          if (!_clientSearchLoading)
            ..._clientOptions.map(
              (option) => ListTile(
                dense: true,
                leading: const Icon(Icons.person_outline),
                title: Text(option.cliente),
                subtitle: Text('ID: ${option.idc}'),
                onTap: () => _openClient(option),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _searchClients(VentasFiltros consulta) async {
    final search = _clientSearchController.text.trim();
    if (search.length < 2 || _clientSearchLoading) return;
    final request = ++_clientSearchRequest;
    setState(() {
      _clientSearchLoading = true;
      _clientSearchDone = false;
    });
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      final results = await ref
          .read(ventasApiProvider)
          .searchClientes(search, suc: consulta.suc);
      if (!mounted || request != _clientSearchRequest) return;
      setState(() {
        _clientOptions = results;
        _clientSearchLoading = false;
        _clientSearchDone = true;
      });
    } catch (_) {
      if (!mounted || request != _clientSearchRequest) return;
      setState(() {
        _clientOptions = const [];
        _clientSearchLoading = false;
        _clientSearchDone = true;
      });
    }
  }

  void _openClient(VentasClienteOpcion selected) {
    if (!mounted) return;
    setState(() {
      _activeClienteId = selected.idc;
      _activeCliente = selected.cliente;
      _showClientSearch = false;
      _clientSearchController.clear();
      _clientOptions = const [];
      _clientSearchDone = false;
    });
  }

  Future<void> _exportPdf(
    BuildContext context,
    WidgetRef ref,
    VentasFiltros consulta,
  ) async {
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!mounted) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportPdf(tipo: 'clientes', filtros: consulta);
      if (!mounted) return;
      final permission = ref.read(ventasCrudPermissionProvider);
      if (permission.isLoading ||
          permission.hasError ||
          permission.asData?.value.canRead != true) {
        return;
      }
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'ventas_cliente_${clienteId}_${_date(DateTime.now())}.pdf',
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar PDF: $error')),
        );
      }
    }
  }

  Future<void> _exportExcel(
    BuildContext context,
    WidgetRef ref,
    VentasFiltros consulta,
  ) async {
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!mounted) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportExcel(tipo: 'clientes', filtros: consulta);
      if (!mounted) return;
      final permission = ref.read(ventasCrudPermissionProvider);
      if (permission.isLoading ||
          permission.hasError ||
          permission.asData?.value.canRead != true) {
        return;
      }
      final saved = await getExcelExporter().save(
        bytes,
        'ventas_cliente_${clienteId}_${_date(DateTime.now())}.xlsx',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? 'Excel generado correctamente.'
                  : 'Exportación cancelada.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar Excel: $error')),
        );
      }
    }
  }

  Widget _chip(String text) => Chip(
    avatar: const Icon(Icons.filter_alt_outlined, size: 16),
    label: Text(text),
  );

  Widget _summary(BuildContext context, String title, String value) => Expanded(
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

  String _granularity(String value) {
    switch (value.toUpperCase()) {
      case 'ANUAL':
        return 'Anual / meses';
      case 'MENSUAL':
        return 'Mensual / días';
      case 'SEMANAL':
        return 'Semanal / días';
      default:
        return 'Diario';
    }
  }

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _money(double value) => formatVentasMoney(value);
}
