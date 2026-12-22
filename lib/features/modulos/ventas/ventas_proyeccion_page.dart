import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:printing/printing.dart';
import 'package:ioe_app/core/excel_exporter.dart';

import 'ventas_models.dart';
import 'ventas_formatters.dart';
import 'ventas_providers.dart';
import 'ventas_skeleton.dart';

class VentasProyeccionPage extends ConsumerStatefulWidget {
  const VentasProyeccionPage({super.key});

  @override
  ConsumerState<VentasProyeccionPage> createState() =>
      _VentasProyeccionPageState();
}

class _VentasProyeccionPageState extends ConsumerState<VentasProyeccionPage> {
  late int _year;
  final _suc = TextEditingController();
  final _conservador = TextEditingController(text: '5');
  final _base = TextEditingController(text: '10');
  final _optimista = TextEditingController(text: '15');
  final _branchChartController = ScrollController();
  late VentasProyeccionRequest _request;

  @override
  void initState() {
    super.initState();
    _year = DateTime.now().year + 1;
    _request = _makeRequest();
  }

  VentasProyeccionRequest _makeRequest() => VentasProyeccionRequest(
    anioObjetivo: _year,
    suc: _suc.text.trim().toUpperCase(),
    conservador: (_parse(_conservador.text) / 100).clamp(-1, 5).toDouble(),
    base: (_parse(_base.text) / 100).clamp(-1, 5).toDouble(),
    optimista: (_parse(_optimista.text) / 100).clamp(-1, 5).toDouble(),
  );

  bool get _canEditRates =>
      ref
          .read(ventasProyeccionProvider(_request))
          .valueOrNull
          ?.puedeModificarPorcentajes ??
      false;
  bool _exporting = false;

  double _parse(String value) =>
      double.tryParse(value.replaceAll(',', '.')) ?? 0;

  void _consultar() => setState(() => _request = _makeRequest());

  Future<void> _guardarPorcentajes() async {
    if (!_canEditRates) return;
    try {
      await saveVentasProjectionConfig(
        permissionFuture: ref.read(ventasCrudPermissionProvider.future),
        api: ref.read(ventasApiProvider),
        anioObjetivo: _year,
        suc: _suc.text.trim().toUpperCase(),
        conservador: (_parse(_conservador.text) / 100).clamp(-1, 5).toDouble(),
        base: (_parse(_base.text) / 100).clamp(-1, 5).toDouble(),
        optimista: (_parse(_optimista.text) / 100).clamp(-1, 5).toDouble(),
      );
      if (mounted) {
        setState(() => _request = _makeRequest());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Porcentajes guardados para el año y sucursal seleccionados.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron guardar los porcentajes: $error'),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _suc.dispose();
    _conservador.dispose();
    _base.dispose();
    _optimista.dispose();
    _branchChartController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(ventasProyeccionProvider(_request), (previous, next) {
      next.whenData(_syncSavedPercentages);
    });
    final async = ref.watch(ventasProyeccionProvider(_request));
    final permissionState = ref.watch(ventasCrudPermissionProvider);
    final permission = permissionState.isLoading || permissionState.hasError
        ? null
        : permissionState.valueOrNull;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/modulos/ventas'),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Metas y proyección de ventas'),
      ),
      body: permission == null || !permission.canRead
          ? const Center(child: Text('Sin permiso de lectura para ventas.'))
          : Container(
              color: const Color(0xFFF4F7FA),
              child: async.when(
                loading: () => const VentasSkeleton(),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('No se pudo consultar la proyección: $error'),
                  ),
                ),
                data: (data) {
                  final canUpdateRates =
                      data.puedeModificarPorcentajes &&
                      permission.canRead &&
                      permission.canCreate &&
                      permission.canUpdate;
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _buildFilters(data, canUpdateRates: canUpdateRates),
                      const SizedBox(height: 16),
                      _buildBody(data),
                    ],
                  );
                },
              ),
            ),
    );
  }

  Widget _buildFilters(VentasProyeccion data, {required bool canUpdateRates}) {
    final allowed = data.sucursales.map((e) => e.suc).toSet();
    final options = <String>{'', ...allowed}.toList()..sort();
    final selected = options.contains(_suc.text.trim().toUpperCase())
        ? _suc.text.trim().toUpperCase()
        : '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            SizedBox(
              width: 140,
              child: DropdownButtonFormField<int>(
                initialValue: _year,
                decoration: const InputDecoration(
                  labelText: 'Año a proyectar',
                  border: OutlineInputBorder(),
                ),
                items: List.generate(5, (i) => _year - 2 + i)
                    .map(
                      (year) =>
                          DropdownMenuItem(value: year, child: Text('$year')),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _year = value;
                      _request = _makeRequest();
                    });
                  }
                },
              ),
            ),
            SizedBox(
              width: 260,
              child: DropdownButtonFormField<String>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Sucursal',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Todas las sucursales'),
                  ),
                  ...options.where((suc) => suc.isNotEmpty).map((suc) {
                    final match = data.sucursales
                        .where((item) => item.suc == suc)
                        .firstOrNull;
                    final label = suc == 'CORDOBA'
                        ? 'Córdoba'
                        : match == null || match.nombre.isEmpty
                        ? suc
                        : '$suc · ${match.nombre}';
                    return DropdownMenuItem(
                      value: suc,
                      child: Text(label, overflow: TextOverflow.ellipsis),
                    );
                  }),
                ],
                onChanged: (value) {
                  setState(() {
                    _suc.text = value ?? '';
                  });
                },
              ),
            ),
            if (canUpdateRates) ...[
              _rateField('Conservador %', _conservador),
              _rateField('Base %', _base),
              _rateField('Optimista %', _optimista),
              OutlinedButton.icon(
                onPressed: _guardarPorcentajes,
                icon: const Icon(Icons.save),
                label: const Text('Guardar porcentajes'),
              ),
            ] else if (!data.puedeModificarPorcentajes)
              const Chip(
                avatar: Icon(Icons.lock_outline),
                label: Text('Porcentajes definidos por JEFE DE VENTAS'),
              )
            else
              const Chip(
                avatar: Icon(Icons.lock_outline),
                label: Text('Sin permiso para actualizar porcentajes'),
              ),
            OutlinedButton.icon(
              onPressed: _exporting ? null : _exportarPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Exportar PDF'),
            ),
            OutlinedButton.icon(
              onPressed: _exporting ? null : _exportarExcel,
              icon: const Icon(Icons.table_view),
              label: const Text('Exportar Excel'),
            ),
            FilledButton.icon(
              onPressed: _consultar,
              icon: const Icon(Icons.search),
              label: const Text('Consultar'),
            ),
          ],
        ),
      ),
    );
  }

  bool get _canDeliverExport {
    if (!mounted) return false;
    final permission = ref.read(ventasCrudPermissionProvider);
    return !permission.isLoading &&
        !permission.hasError &&
        permission.valueOrNull?.canRead == true;
  }

  Future<void> _exportarPdf() async {
    setState(() => _exporting = true);
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!_canDeliverExport) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportProyeccionPdf(
            anioObjetivo: _year,
            suc: _suc.text.trim().toUpperCase(),
          );
      if (!_canDeliverExport) return;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'metas_proyeccion_$_year.pdf',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar el PDF: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportarExcel() async {
    setState(() => _exporting = true);
    try {
      await requireVentasRead(ref.read(ventasCrudPermissionProvider.future));
      if (!_canDeliverExport) return;
      final bytes = await ref
          .read(ventasApiProvider)
          .exportProyeccionExcel(
            anioObjetivo: _year,
            suc: _suc.text.trim().toUpperCase(),
          );
      if (!_canDeliverExport) return;
      await getExcelExporter().save(bytes, 'metas_proyeccion_$_year.xlsx');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar el Excel: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _syncSavedPercentages(VentasProyeccion data) {
    if (!_canEditRates) return;
    final values = <TextEditingController, double>{
      _conservador: data.crecimientoConservador * 100,
      _base: data.crecimientoBase * 100,
      _optimista: data.crecimientoOptimista * 100,
    };
    for (final entry in values.entries) {
      final expected = entry.value.toStringAsFixed(
        entry.value.truncateToDouble() == entry.value ? 0 : 2,
      );
      if (entry.key.text != expected && !_isControllerFocused(entry.key)) {
        entry.key.text = expected;
      }
    }
  }

  bool _isControllerFocused(TextEditingController controller) =>
      FocusManager.instance.primaryFocus?.hasFocus == true &&
      (FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<TextField>()
              ?.controller ==
          controller);

  Widget _rateField(String label, TextEditingController controller) => SizedBox(
    width: 130,
    child: TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: '%',
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _buildBody(VentasProyeccion data) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Indicadores de proyección',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _kpi('Cierre base anterior', data.cierreBaseAnterior),
          _kpi('Meta conservadora', data.conservador),
          _kpi('Meta base', data.base),
          _kpi('Meta optimista', data.optimista),
          _kpi('Venta real del año', data.ventaRealObjetivo),
          _kpiPercent('Cumplimiento meta base', data.cumplimientoBase),
          _kpi('Diferencia contra meta', data.diferenciaBase),
        ],
      ),
      const SizedBox(height: 18),
      const Text(
        'Metas mensuales',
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
                'Metas mensuales de ${data.anioObjetivo}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'La meta base se distribuye usando el peso histórico de los dos años anteriores. Sucursal: ${data.suc?.isNotEmpty == true ? data.suc : 'Todas'}.',
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Mes')),
                    DataColumn(label: Text('Peso')),
                    DataColumn(label: Text('Conservador')),
                    DataColumn(label: Text('Base / meta')),
                    DataColumn(label: Text('Optimista')),
                  ],
                  rows: data.meses
                      .map(
                        (row) => DataRow(
                          cells: [
                            DataCell(Text(row.etiqueta)),
                            DataCell(
                              Text('${(row.peso * 100).toStringAsFixed(1)}%'),
                            ),
                            DataCell(Text(_money(row.conservador))),
                            DataCell(Text(_money(row.base))),
                            DataCell(Text(_money(row.optimista))),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      const Text(
        'Gráficas de seguimiento',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _buildCharts(data),
      const SizedBox(height: 18),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Comparativo por sucursal',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${data.desempenoSucursales.where((row) => row.cumplimiento < 100).length} sucursal(es) por debajo de la meta base.',
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('#')),
                    DataColumn(label: Text('Sucursal')),
                    DataColumn(label: Text('Meta base')),
                    DataColumn(label: Text('Venta real')),
                    DataColumn(label: Text('Diferencia')),
                    DataColumn(label: Text('Cumplimiento')),
                    DataColumn(label: Text('Estado')),
                  ],
                  rows: data.desempenoSucursales.asMap().entries.map((entry) {
                    final row = entry.value;
                    final cumple = row.cumplimiento >= 100;
                    return DataRow(
                      cells: [
                        DataCell(Text('${entry.key + 1}')),
                        DataCell(
                          Text(
                            row.nombre.isEmpty
                                ? row.suc
                                : '${row.suc} · ${row.nombre}',
                          ),
                        ),
                        DataCell(Text(_money(row.metaBase))),
                        DataCell(Text(_money(row.ventaReal))),
                        DataCell(Text(_money(row.diferencia))),
                        DataCell(
                          Text('${row.cumplimiento.toStringAsFixed(2)}%'),
                        ),
                        DataCell(
                          Text(
                            cumple ? 'Cumple' : 'Atención',
                            style: TextStyle(
                              color: cumple
                                  ? const Color(0xFF1B8A3A)
                                  : const Color(0xFFB33A3A),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Seguimiento de venta real contra meta base',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'La venta real proviene de las mismas transacciones utilizadas en el análisis de ventas. El acumulado permite medir el avance hasta cada mes.',
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Mes')),
                    DataColumn(label: Text('Meta base')),
                    DataColumn(label: Text('Venta real')),
                    DataColumn(label: Text('Diferencia')),
                    DataColumn(label: Text('Venta acumulada')),
                    DataColumn(label: Text('Meta acumulada')),
                    DataColumn(label: Text('Cumplimiento acumulado')),
                  ],
                  rows: data.meses
                      .map(
                        (row) => DataRow(
                          cells: [
                            DataCell(Text(row.etiqueta)),
                            DataCell(Text(_money(row.base))),
                            DataCell(Text(_money(row.ventaReal))),
                            DataCell(Text(_money(row.diferenciaBase))),
                            DataCell(Text(_money(row.ventaRealAcumulada))),
                            DataCell(Text(_money(row.metaBaseAcumulada))),
                            DataCell(
                              Text(
                                '${row.cumplimientoBaseAcumulado.toStringAsFixed(2)}%',
                              ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Histórico mensual usado como base',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Año')),
                    DataColumn(label: Text('Mes')),
                    DataColumn(label: Text('Venta neta')),
                  ],
                  rows: data.historico
                      .map(
                        (row) => DataRow(
                          cells: [
                            DataCell(Text('${row.anio}')),
                            DataCell(Text(_month(row.mes))),
                            DataCell(Text(_money(row.ventaNeta))),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _buildCharts(VentasProyeccion data) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Venta real contra meta base por mes',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              RepaintBoundary(
                child: SizedBox(
                  height: 280,
                  child: LineChart(
                    LineChartData(
                      minY: 0,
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
                                final mes =
                                    index >= 0 && index < data.meses.length
                                    ? _month(data.meses[index].mes)
                                    : 'Periodo';
                                final serie = spot.barIndex == 0
                                    ? 'Venta real'
                                    : 'Meta base';
                                return LineTooltipItem(
                                  '$serie\n${_money(spot.y)}\n$mes',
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
                            reservedSize: 62,
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: data.meses.length <= 12,
                            getTitlesWidget: (value, meta) {
                              final index = value.round();
                              if (index < 0 || index >= data.meses.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _month(data.meses[index].mes).substring(0, 3),
                                  style: const TextStyle(fontSize: 10),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: data.meses
                              .asMap()
                              .entries
                              .map(
                                (entry) => FlSpot(
                                  entry.key.toDouble(),
                                  entry.value.ventaReal,
                                ),
                              )
                              .toList(),
                          isCurved: true,
                          color: const Color(0xFF0B1C35),
                          barWidth: 3,
                          dotData: const FlDotData(show: false),
                        ),
                        LineChartBarData(
                          spots: data.meses
                              .asMap()
                              .entries
                              .map(
                                (entry) => FlSpot(
                                  entry.key.toDouble(),
                                  entry.value.base,
                                ),
                              )
                              .toList(),
                          isCurved: true,
                          color: const Color(0xFF2C78C4),
                          barWidth: 3,
                          dashArray: [6, 4],
                          dotData: const FlDotData(show: false),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Wrap(
                spacing: 18,
                children: [
                  Text(
                    '● Venta real',
                    style: TextStyle(color: Color(0xFF0B1C35)),
                  ),
                  Text(
                    '● Meta base',
                    style: TextStyle(color: Color(0xFF2C78C4)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Venta real y meta base por sucursal',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              Scrollbar(
                controller: _branchChartController,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _branchChartController,
                  scrollDirection: Axis.horizontal,
                  child: RepaintBoundary(
                    child: SizedBox(
                      width: math.max(
                        900.0,
                        data.desempenoSucursales.length * 110.0,
                      ),
                      height: 300,
                      child: BarChart(
                        BarChartData(
                          maxY: _maxBranchValue(data) * 1.15,
                          gridData: const FlGridData(show: true),
                          borderData: FlBorderData(show: false),
                          barTouchData: BarTouchData(
                            enabled: true,
                            touchTooltipData: BarTouchTooltipData(
                              fitInsideHorizontally: true,
                              fitInsideVertically: true,
                              maxContentWidth: 220,
                              getTooltipItem:
                                  (group, groupIndex, rod, rodIndex) {
                                    final sucursal =
                                        groupIndex >= 0 &&
                                            groupIndex <
                                                data.desempenoSucursales.length
                                        ? data
                                              .desempenoSucursales[groupIndex]
                                              .suc
                                        : 'Sucursal';
                                    final serie = rodIndex == 0
                                        ? 'Venta real'
                                        : 'Meta base';
                                    return BarTooltipItem(
                                      '$sucursal\n$serie\n${_money(rod.toY)}',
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
                                reservedSize: 62,
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles:
                                    data.desempenoSucursales.length <= 12,
                                getTitlesWidget: (value, meta) {
                                  final index = value.round();
                                  if (index < 0 ||
                                      index >=
                                          data.desempenoSucursales.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      data.desempenoSucursales[index].suc,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: data.desempenoSucursales
                              .asMap()
                              .entries
                              .map(
                                (entry) => BarChartGroupData(
                                  x: entry.key,
                                  barRods: [
                                    BarChartRodData(
                                      toY: entry.value.ventaReal,
                                      color: const Color(0xFF0B1C35),
                                      width: 12,
                                      borderRadius: BorderRadius.zero,
                                    ),
                                    BarChartRodData(
                                      toY: entry.value.metaBase,
                                      color: const Color(0xFF2C78C4),
                                      width: 12,
                                      borderRadius: BorderRadius.zero,
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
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
    ],
  );

  double _maxBranchValue(VentasProyeccion data) {
    var maxValue = 1.0;
    for (final row in data.desempenoSucursales) {
      if (row.ventaReal > maxValue) maxValue = row.ventaReal;
      if (row.metaBase > maxValue) maxValue = row.metaBase;
    }
    return maxValue;
  }

  Widget _kpi(String label, double value) => SizedBox(
    width: 230,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            const SizedBox(height: 8),
            Text(
              _money(value),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _kpiPercent(String label, double value) => SizedBox(
    width: 230,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            const SizedBox(height: 8),
            Text(
              '${value.toStringAsFixed(2)}%',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );

  String _money(double value) => formatVentasMoney(value);
  String _month(int month) => const [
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
}
