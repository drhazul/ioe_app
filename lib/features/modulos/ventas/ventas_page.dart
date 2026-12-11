import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/app_theme.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/core/excel_exporter.dart';
import 'package:printing/printing.dart';
import 'package:fl_chart/fl_chart.dart';

import 'ventas_models.dart';
import 'ventas_formatters.dart';
import 'ventas_providers.dart';
import 'ventas_skeleton.dart';
import 'ventas_local_filter_panel.dart';

class VentasPage extends ConsumerStatefulWidget {
  const VentasPage({super.key});

  @override
  ConsumerState<VentasPage> createState() => _VentasPageState();
}

class _VentasPageState extends ConsumerState<VentasPage> {
  static const int _jefeVentasRoleId = 15011;
  static const String _jefeOperacionesUsername = '5001';
  late VentasFiltros _filtros;
  bool _contextReady = false;
  bool _isAdmin = false;
  final Set<String> _sucursalOptions = {
    '',
    'DF01',
    'DF04',
    'DF05',
    'DF06',
    'DF14',
    'DF16',
    'DF24',
    'CORDOBA',
  };
  bool _exporting = false;
  double _exportProgress = 0;
  String _exportStage = '';
  final ScrollController _trendChartController = ScrollController();
  final _detalleBusquedaController = TextEditingController();

  @override
  void dispose() {
    _trendChartController.dispose();
    _detalleBusquedaController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final firstDay = DateTime(now.year, 1, 1);
    final today = DateTime(now.year, now.month, now.day);
    _filtros = VentasFiltros(desde: firstDay, hasta: today);
    _loadUserContext();
  }

  @override
  Widget build(BuildContext context) {
    if (!_contextReady) {
      return Scaffold(
        appBar: AppBar(title: const Text('Análisis de ventas')),
        body: const VentasSkeleton(),
      );
    }

    final resumenAsync = ref.watch(ventasResumenProvider(_filtros));
    return Scaffold(
      appBar: AppBar(title: const Text('Análisis de ventas')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.canvas, AppColors.canvasAlt],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: resumenAsync.when(
          loading: () => const VentasSkeleton(),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No se pudo consultar ventas: ${apiErrorMessage(error)}',
              ),
            ),
          ),
          data: (resumen) => _buildBody(resumen),
        ),
      ),
    );
  }

  Widget _buildBody(VentasResumen resumen) {
    final query = _detalleBusquedaController.text.trim().toLowerCase();
    final productos = resumen.productos
        .where((item) {
          if (query.isEmpty) return true;
          final text =
              '${item.descripcion ?? ''} ${item.art ?? ''} ${item.upc ?? ''}'
                  .toLowerCase();
          return text.contains(query);
        })
        .toList(growable: false);
    final sucursales = resumen.sucursales
        .where((item) {
          if (query.isEmpty) return true;
          return '${item.suc ?? ''} ${item.nombre ?? ''}'
              .toLowerCase()
              .contains(query);
        })
        .toList(growable: false);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(ventasResumenProvider(_filtros));
        await ref.read(ventasResumenProvider(_filtros).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _buildFilters(resumen),
          const SizedBox(height: 16),
          _sectionHeading('Indicadores principales'),
          const SizedBox(height: 8),
          _buildSummaryGrid(resumen),
          const SizedBox(height: 12),
          _sectionHeading('Comparativa y tendencia'),
          const SizedBox(height: 8),
          _buildGrowthCard(resumen),
          const SizedBox(height: 20),
          _buildAnalysisAccess(),
          const SizedBox(height: 20),
          _buildTrend(resumen.tendencia, resumen.tendenciaGranularidad),
          const SizedBox(height: 20),
          _sectionHeading('Detalle comercial'),
          const SizedBox(height: 8),
          VentasLocalFilterPanel(
            title: 'Filtrar detalle comercial',
            description:
                'Busca productos o sucursales en los resultados cargados.',
            visible: productos.length + sucursales.length,
            total: resumen.productos.length + resumen.sucursales.length,
            searchController: _detalleBusquedaController,
            searchLabel: 'Buscar producto o sucursal',
            searchHint: 'Descripción, código o sucursal',
            onSearch: (_) => setState(() {}),
            onClear: () {
              _detalleBusquedaController.clear();
              setState(() {});
            },
          ),
          const SizedBox(height: 12),
          _buildProducts(productos),
          const SizedBox(height: 20),
          _buildBranches(sucursales),
        ],
      ),
    );
  }

  Widget _sectionHeading(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildAnalysisAccess() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Análisis y planeación',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Accesos directos a los análisis que se utilizan después del resumen ejecutivo.',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.go('/modulos/ventas/proyeccion'),
                  icon: const Icon(Icons.trending_up),
                  label: const Text('Metas y proyección'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/modulos/ventas/clientes'),
                  icon: const Icon(Icons.table_chart),
                  label: const Text('Ventas por cliente'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/modulos/ventas/productos'),
                  icon: const Icon(Icons.insights_outlined),
                  label: const Text('Productos y clientes'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.go('/modulos/ventas/riesgo-clientes'),
                  icon: const Icon(Icons.warning_amber_rounded),
                  label: const Text('Riesgo de clientes'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.go('/modulos/ventas/rendimiento-productos'),
                  icon: const Icon(Icons.analytics_outlined),
                  label: const Text('Rendimiento de productos'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters(VentasResumen resumen) {
    final sucursalesData = resumen.sucursales;
    final sucursales = <String>{
      ..._sucursalOptions,
      ...sucursalesData
          .map((item) => item.suc ?? '')
          .where((value) => value.isNotEmpty),
    }.toList()..sort();
    _sucursalOptions.addAll(sucursales);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const SizedBox(
              width: double.infinity,
              child: Text(
                'Periodo de consulta',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            _dateButton('Desde', _filtros.desde, (date) {
              if (date == null) return;
              setState(() {
                _filtros = _filtros.copyWith(
                  desde: date.isAfter(_filtros.hasta) ? _filtros.hasta : date,
                );
              });
            }),
            _dateButton('Hasta', _filtros.hasta, (date) {
              if (date == null) return;
              setState(() {
                _filtros = _filtros.copyWith(
                  hasta: date.isBefore(_filtros.desde) ? _filtros.desde : date,
                );
              });
            }),
            const SizedBox(
              width: double.infinity,
              child: Text(
                'Segmentación',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(
              width: 180,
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
                onChanged: _isAdmin
                    ? (value) => setState(
                        () => _filtros = _filtros.copyWith(suc: value ?? ''),
                      )
                    : null,
              ),
            ),
            SizedBox(
              width: 240,
              child: TextFormField(
                initialValue: _filtros.cliente,
                key: ValueKey('ventas-cliente-${_filtros.cliente}'),
                decoration: const InputDecoration(
                  labelText: 'Cliente',
                  hintText: 'Código o nombre',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onFieldSubmitted: (value) => setState(
                  () => _filtros = _filtros.copyWith(cliente: value.trim()),
                ),
              ),
            ),
            const SizedBox(
              width: double.infinity,
              child: Text(
                'Acciones',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.icon(
              onPressed: () => setState(() {}),
              icon: const Icon(Icons.search),
              label: const Text('Consultar'),
            ),
            OutlinedButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.clear_all),
              label: const Text('Limpiar filtros'),
            ),
            OutlinedButton.icon(
              onPressed: _exporting ? null : () => _exportPdf(resumen),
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
              onPressed: _exporting ? null : () => _exportExcel(resumen),
              icon: const Icon(Icons.table_view),
              label: const Text('Exportar Excel'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf(VentasResumen resumen) async {
    setState(() {
      _exporting = true;
      _exportProgress = 0;
      _exportStage = 'Preparando';
    });
    try {
      await Future<void>.delayed(Duration.zero);
      final filename = 'ventas_resumen_${_formatDate(DateTime.now())}.pdf';
      setState(() => _exportStage = 'Generando PDF en servidor');
      final bytes = await ref
          .read(ventasApiProvider)
          .exportPdf(
            tipo: 'general',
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

  Future<void> _exportExcel(VentasResumen resumen) async {
    setState(() => _exporting = true);
    try {
      final filename = 'ventas_resumen_${_formatDate(DateTime.now())}.xlsx';
      final bytes = await ref
          .read(ventasApiProvider)
          .exportExcel(tipo: 'general', filtros: _filtros);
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

  void _clearFilters() {
    final now = DateTime.now();
    setState(
      () => _filtros = VentasFiltros(
        desde: DateTime(now.year, 1, 1),
        hasta: DateTime(now.year, now.month, now.day),
      ),
    );
  }

  Widget _dateButton(
    String label,
    DateTime date,
    ValueChanged<DateTime?> onSelected,
  ) {
    return OutlinedButton.icon(
      onPressed: () async {
        final selected = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        onSelected(selected);
      },
      icon: const Icon(Icons.calendar_month),
      label: Text('$label: ${_formatDate(date)}'),
    );
  }

  Widget _buildSummaryGrid(VentasResumen resumen) {
    final items = [
      ('Venta bruta', resumen.ventaBruta, Icons.trending_up),
      ('Devoluciones', resumen.devoluciones, Icons.assignment_return),
      ('Venta neta', resumen.ventaNeta, Icons.point_of_sale),
      ('Ticket promedio', resumen.ticketPromedio, Icons.receipt_long),
      ('Clientes', resumen.clientes.toDouble(), Icons.people_alt),
      ('Tickets', resumen.tickets.toDouble(), Icons.receipt),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth < 720
            ? (constraints.maxWidth - 10) / 2
            : (constraints.maxWidth - 30) / 4;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: _MetricCard(
                  title: item.$1,
                  value: item.$1 == 'Clientes' || item.$1 == 'Tickets'
                      ? formatVentasNumber(item.$2, decimals: 0)
                      : _money(item.$2),
                  icon: item.$3,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildProducts(List<VentasProducto> products) {
    return _SectionCard(
      title: 'Productos más vendidos',
      child: products.isEmpty
          ? const Text('No hay productos en el periodo seleccionado.')
          : Column(
              children: [
                for (var index = 0; index < products.length; index++)
                  ListTile(
                    dense: true,
                    leading: CircleAvatar(child: Text('${index + 1}')),
                    title: Text(
                      products[index].descripcion ??
                          products[index].art ??
                          'Sin descripción',
                    ),
                    subtitle: Text(
                      '${formatVentasNumber(products[index].unidades)} unidades · ${products[index].art ?? products[index].upc ?? ''}',
                    ),
                    trailing: Text(_money(products[index].ventaNeta)),
                  ),
              ],
            ),
    );
  }

  Widget _buildGrowthCard(VentasResumen resumen) {
    final growth = resumen.comparativa.crecimientoPorcentual;
    final hasPrevious = resumen.comparativa.periodoAnteriorDesde.isNotEmpty;
    final positive = (growth ?? 0) >= 0;
    final label = growth == null
        ? 'Sin base comparable'
        : '${positive ? '+' : ''}${growth.toStringAsFixed(2)}%';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              growth == null
                  ? Icons.remove_circle_outline
                  : positive
                  ? Icons.trending_up
                  : Icons.trending_down,
              color: growth == null
                  ? AppColors.muted
                  : positive
                  ? Colors.green.shade700
                  : Colors.red.shade700,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Crecimiento contra periodo anterior'),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: growth == null
                          ? AppColors.muted
                          : positive
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                  ),
                  if (hasPrevious)
                    Text(
                      'Periodo anterior: ${resumen.comparativa.periodoAnteriorDesde} a ${resumen.comparativa.periodoAnteriorHasta} · ${_money(resumen.comparativa.ventaNetaAnterior)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrend(List<VentasTendencia> trend, String granularidad) {
    if (trend.isEmpty) {
      return const SizedBox.shrink();
    }
    final normalized = _aggregateTrend(trend, granularidad);
    final visible = normalized.length > 90
        ? normalized.sublist(normalized.length - 90)
        : normalized;
    final maxValue = visible.fold<double>(
      0,
      (max, item) => item.ventaNeta > max ? item.ventaNeta : max,
    );
    final chartWidth = math.max(900.0, visible.length * 80.0);
    return _SectionCard(
      title:
          'Tendencia de venta neta · ${_granularityLabelFromCode(granularidad)}',
      child: Scrollbar(
        controller: _trendChartController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _trendChartController,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: chartWidth,
            height: 260,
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
                          final period = index >= 0 && index < visible.length
                              ? _trendTooltipLabel(
                                  visible[index].fecha,
                                  granularidad,
                                )
                              : '';
                          return LineTooltipItem(
                            '${_money(spot.y)}\n$period',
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
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 64),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: visible.length <= 12,
                      interval: visible.length > 12
                          ? (visible.length / 6).ceilToDouble()
                          : 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.round();
                        if (index < 0 || index >= visible.length) {
                          return const SizedBox.shrink();
                        }
                        final date = _trendLabel(
                          visible[index].fecha,
                          granularidad,
                        );
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            date,
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var index = 0; index < visible.length; index++)
                        FlSpot(index.toDouble(), visible[index].ventaNeta),
                    ],
                    isCurved: true,
                    barWidth: 3,
                    color: AppColors.navy,
                    dotData: FlDotData(show: visible.length <= 31),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.navy.withValues(alpha: 0.10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _granularityLabelFromCode(String value) {
    switch (value.toUpperCase()) {
      case 'ANUAL':
        return 'por año';
      case 'MENSUAL':
        return 'por mes';
      case 'SEMANAL':
        return 'por semana';
      default:
        return 'por día';
    }
  }

  List<VentasTendencia> _aggregateTrend(
    List<VentasTendencia> trend,
    String granularidad,
  ) {
    final code = granularidad.toUpperCase();
    if (code == 'DIARIO' || trend.length <= 1) return trend;

    final grouped = <String, VentasTendencia>{};
    for (final item in trend) {
      final key = switch (code) {
        'ANUAL' =>
          item.fecha.length >= 4 ? item.fecha.substring(0, 4) : item.fecha,
        'MENSUAL' =>
          item.fecha.length >= 7 ? item.fecha.substring(0, 7) : item.fecha,
        'SEMANAL' => _weekStart(item.fecha),
        _ => item.fecha,
      };
      final current = grouped[key];
      grouped[key] = current == null
          ? VentasTendencia(
              fecha: key,
              ventaNeta: item.ventaNeta,
              tickets: item.tickets,
            )
          : VentasTendencia(
              fecha: key,
              ventaNeta: current.ventaNeta + item.ventaNeta,
              tickets: current.tickets + item.tickets,
            );
    }
    return grouped.values.toList(growable: false);
  }

  String _weekStart(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    final monday = parsed.subtract(Duration(days: parsed.weekday - 1));
    return _formatDate(monday);
  }

  String _trendLabel(String value, String granularidad) {
    switch (granularidad.toUpperCase()) {
      case 'ANUAL':
        return value;
      case 'MENSUAL':
        final parts = value.split('-');
        if (parts.length == 2) {
          const months = <String>[
            'Ene',
            'Feb',
            'Mar',
            'Abr',
            'May',
            'Jun',
            'Jul',
            'Ago',
            'Sep',
            'Oct',
            'Nov',
            'Dic',
          ];
          final month = int.tryParse(parts[1]);
          if (month != null && month >= 1 && month <= 12) {
            return '${months[month - 1]} ${parts[0]}';
          }
        }
        return value;
      case 'SEMANAL':
        return 'Sem. ${value.length >= 10 ? value.substring(5) : value}';
      default:
        return value.length >= 10 ? value.substring(5) : value;
    }
  }

  String _trendTooltipLabel(String value, String granularidad) {
    switch (granularidad.toUpperCase()) {
      case 'ANUAL':
        return 'Año $value';
      case 'MENSUAL':
        final parts = value.split('-');
        if (parts.length == 2) {
          const months = <String>[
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
          final month = int.tryParse(parts[1]);
          if (month != null && month >= 1 && month <= 12) {
            return 'Mes: ${months[month - 1]} ${parts[0]}';
          }
        }
        return 'Mes: $value';
      case 'SEMANAL':
        return 'Semana iniciada: $value';
      default:
        return 'Día: $value';
    }
  }

  Widget _buildBranches(List<VentasSucursal> branches) {
    return _SectionCard(
      title: 'Comparativa y ranking por sucursal',
      child: branches.isEmpty
          ? const Text('No hay sucursales en el periodo seleccionado.')
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('#')),
                  DataColumn(label: Text('Sucursal')),
                  DataColumn(label: Text('Venta neta')),
                  DataColumn(label: Text('Periodo anterior')),
                  DataColumn(label: Text('Crecimiento')),
                  DataColumn(label: Text('% participación')),
                  DataColumn(label: Text('Tickets')),
                ],
                rows: branches
                    .asMap()
                    .entries
                    .map((entry) {
                      final index = entry.key;
                      final branch = entry.value;
                      final growth = branch.crecimientoPorcentual;
                      final positive = (growth ?? 0) >= 0;
                      return DataRow(
                        cells: [
                          DataCell(Text('${index + 1}')),
                          DataCell(
                            Text(
                              '${branch.suc ?? ''} ${branch.nombre ?? ''}'
                                  .trim(),
                            ),
                          ),
                          DataCell(Text(_money(branch.ventaNeta))),
                          DataCell(Text(_money(branch.ventaNetaAnterior))),
                          DataCell(
                            Text(
                              growth == null
                                  ? 'Sin base'
                                  : '${positive ? '+' : ''}${growth.toStringAsFixed(2)}%',
                              style: TextStyle(
                                color: growth == null
                                    ? AppColors.muted
                                    : positive
                                    ? Colors.green.shade700
                                    : Colors.red.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              '${branch.participacionPorcentual.toStringAsFixed(2)}%',
                            ),
                          ),
                          DataCell(
                            Text(
                              formatVentasNumber(branch.tickets, decimals: 0),
                            ),
                          ),
                        ],
                      );
                    })
                    .toList(growable: false),
              ),
            ),
    );
  }

  Future<void> _loadUserContext() async {
    final token = await ref.read(storageProvider).getAccessToken();
    var isAdmin = false;
    var suc = '';
    if (token != null && token.isNotEmpty) {
      try {
        final parts = token.split('.');
        if (parts.length == 3) {
          final payload =
              json.decode(
                    utf8.decode(
                      base64Url.decode(base64Url.normalize(parts[1])),
                    ),
                  )
                  as Map;
          final roleId = (payload['roleId'] as num?)?.toInt() ?? 0;
          final username = (payload['username'] ?? '').toString().trim();
          isAdmin =
              roleId == 1 ||
              roleId == _jefeVentasRoleId ||
              username.toUpperCase() == _jefeOperacionesUsername ||
              username.toUpperCase() == 'ADMIN';
          suc = (payload['suc'] ?? '').toString().trim().toUpperCase();
        }
      } catch (_) {
        // El backend sigue siendo la autoridad de seguridad.
      }
    }
    if (!mounted) return;
    setState(() {
      _isAdmin = isAdmin;
      _filtros = _filtros.copyWith(suc: isAdmin ? '' : suc);
      _contextReady = true;
    });
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _money(double value) => formatVentasMoney(value);
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.navy),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(value, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
