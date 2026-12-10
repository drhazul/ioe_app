import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/app_theme.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/excel_exporter.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_models.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../etiqueta/ticket_ords_legacy_layout.dart';
import 'ordenes_trabajo_models.dart';
import 'ordenes_trabajo_providers.dart';

class OrdenesTrabajoPage extends ConsumerStatefulWidget {
  const OrdenesTrabajoPage({
    super.key,
    this.panelMode = OrdenesTrabajoPanelMode.operativo,
    this.initialAction,
    this.isReportesTaller = false,
  });

  final OrdenesTrabajoPanelMode panelMode;
  final OrdenesTrabajoInitialAction? initialAction;
  final bool isReportesTaller;

  @override
  ConsumerState<OrdenesTrabajoPage> createState() => _OrdenesTrabajoPageState();
}

class _OrdenesTrabajoPageState extends ConsumerState<OrdenesTrabajoPage> {
  StateProvider<OrdenesTrabajoFilter> get _filterProvider =>
      widget.isReportesTaller
      ? ordenesTrabajoReportFilterProvider
      : ordenesTrabajoFilterProvider(widget.panelMode);

  Widget _buildPanelLoadError(Object error) {
    final dioError = error is DioException ? error : null;
    final statusCode = dioError?.response?.statusCode;
    final requestPath = dioError?.requestOptions.uri.path;
    final detail = apiErrorMessage(
      error,
      fallback: 'No se pudo cargar la información del panel.',
    );
    final isMissingOrdFilter =
        statusCode == 404 &&
        detail.toUpperCase().contains(
          'ORD NO ENCONTRADA O SIN ACCESO POR SUCURSAL',
        );
    final message = isMissingOrdFilter
        ? 'La ORD indicada no está disponible para este usuario o sucursal.'
        : statusCode == 404
        ? 'La API no encontró el recurso solicitado.'
        : detail;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No se pudo cargar el panel',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (statusCode != null || requestPath != null) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (statusCode != null) 'HTTP $statusCode',
                    if (requestPath != null) 'GET $requestPath',
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
              if (statusCode == 404 && detail != message) ...[
                const SizedBox(height: 8),
                Text(
                  'Respuesta: $detail',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              if (isMissingOrdFilter &&
                  (ref.read(_filterProvider).iord ?? '').trim().isNotEmpty) ...[
                FilledButton.icon(
                  onPressed: _clearUnavailableIordFilter,
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: const Text('Quitar filtro ORD y cargar órdenes'),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                onPressed: () => ref.invalidate(_panelProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clearUnavailableIordFilter() {
    final currentFilter = ref.read(_filterProvider);
    ref.read(_filterProvider.notifier).state = currentFilter.copyWith(
      iord: null,
      page: 1,
    );
    _iordCtrl.clear();
    setState(() => _selectedIords.clear());
    ref.invalidate(_panelProvider);
  }

  AutoDisposeFutureProvider<OrdenTrabajoPanelResponse> get _panelProvider =>
      widget.isReportesTaller
      ? ordenesTrabajoReportPanelProvider
      : ordenesTrabajoPanelProvider(widget.panelMode);

  bool get _requiresManualFilterBeforeResults =>
      widget.isReportesTaller ||
      widget.panelMode == OrdenesTrabajoPanelMode.estado;

  bool get _usesEstadoPageSize =>
      !widget.isReportesTaller &&
      widget.panelMode == OrdenesTrabajoPanelMode.estado;

  bool get _showServiceColumn =>
      !widget.isReportesTaller &&
      widget.panelMode == OrdenesTrabajoPanelMode.operativo;

  bool get _isControlCalidadReportUser {
    if (!widget.isReportesTaller) return false;
    final roleCode = ref.read(_panelProvider).valueOrNull?.roleCode ?? '';
    return roleCode.trim().toUpperCase() == 'CONTROL_CALIDAD';
  }

  static const String _recibirRolHint =
      'Los encargados de maquila solo pueden recibir ORDs TALLADO y los encargados de bisel solo ORDs BISELADO. Admin y jefe de taller pueden recibir ambas. Analista/Analista ORD solo pueden recibir ORDs con laboratorio externo.';

  static const Map<String, double> _defaultColumnWidths = <String, double>{
    'SUC': 80,
    'TIPO': 95,
    'OPV': 170,
    'LABORATORIO': 170,
    'IORD': 145,
    'CLIENTE': 260,
    'DESCRIPCION': 260,
    'SERVICIO': 260,
    'CTD': 70,
    'PRECIO_COBRADO': 130,
    'COSTO_ARTICULO': 120,
    'COSTO_MATERIAL': 140,
    'COSTO_SERVICIO': 120,
    'RESPONSABLE_MERMA': 240,
    'MOTIVO': 220,
    'FLUJO': 160,
    'TIEMPO_POR_FLUJO': 120,
    'QUIEN_REALIZO': 200,
    'ASIGNADO': 190,
    'F_SOL': 95,
    'F_ENT': 95,
  };
  static const Map<String, String> _columnTitles = <String, String>{
    'SUC': 'SUC',
    'TIPO': 'Tipo',
    'OPV': 'OPV',
    'LABORATORIO': 'Laboratorio',
    'IORD': 'IORD',
    'CLIENTE': 'Cliente',
    'DESCRIPCION': 'Descripcion',
    'SERVICIO': 'Servicio',
    'CTD': 'CTD',
    'PRECIO_COBRADO': 'Precio cobrado',
    'COSTO_SERVICIO': 'Costo del servicio',
    'COSTO_ARTICULO': 'Costo del artículo',
    'COSTO_MATERIAL': 'Costo del material',
    'RESPONSABLE_MERMA': 'Responsable de merma',
    'MOTIVO': 'Motivo',
    'FLUJO': 'Flujo',
    'TIEMPO_POR_FLUJO': 'Tiempo por flujo',
    'QUIEN_REALIZO': 'Realizó movimiento',
    'ASIGNADO': 'Asignado',
    'F_SOL': 'F. sol',
    'F_ENT': 'F. ent',
  };
  static const double _legacyEtiquetaWidthMm = 76;
  static const double _legacyEtiquetaHeightMm = 51;

  final _iordCtrl = TextEditingController();
  final _idfolCtrl = TextEditingController();
  final _clientCtrl = TextEditingController();
  final _sucCtrl = TextEditingController();
  final _ordEnviarCtrl = TextEditingController();
  String? _tipoValue;
  String? _laboratorioId;
  String? _estseguValue;
  String? _asignValue;
  bool _otrosValue = false;

  DateTime? _fecIni;
  DateTime? _fecFin;

  bool _contextReady = false;
  bool _isAdmin = false;
  String _userSuc = '';
  bool _initialActionHandled = false;
  bool _loadingSucursalOptions = false;
  bool _loadingAsignadoOptions = false;
  bool _exportingExcel = false;
  String? _lastAsignadosSuc;
  List<OrdenTrabajoSucursalOption> _sucursalOptions =
      const <OrdenTrabajoSucursalOption>[];
  List<OrdenTrabajoColaboradorOption> _asignadoOptions =
      const <OrdenTrabajoColaboradorOption>[];

  final Set<String> _selectedIords = <String>{};
  double _filterFontSize = 13;
  double _tableFontSize = 13;
  final Map<String, double> _columnWidths = <String, double>{};
  double _columnWidthsFontRef = 13;

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  @override
  void dispose() {
    _iordCtrl.dispose();
    _idfolCtrl.dispose();
    _clientCtrl.dispose();
    _sucCtrl.dispose();
    _ordEnviarCtrl.dispose();
    super.dispose();
  }

  String? _resolveRequestedSucForOps([String? fallbackSuc]) {
    final fromFilter = _sucCtrl.text.trim().toUpperCase();
    if (fromFilter.isNotEmpty) return fromFilter;
    final fromFallback = (fallbackSuc ?? '').trim().toUpperCase();
    if (fromFallback.isNotEmpty) return fromFallback;
    return null;
  }

  void _restoreFilterInputs(OrdenesTrabajoFilter filter) {
    _iordCtrl.text = filter.iord ?? '';
    _idfolCtrl.text = filter.idfol ?? '';
    _clientCtrl.text = filter.client ?? '';
    _sucCtrl.text = filter.suc ?? '';
    _tipoValue = filter.tipo;
    _laboratorioId = filter.labor;
    _estseguValue = filter.estsegu;
    _asignValue = filter.asign;
    _otrosValue = filter.otros;
    _fecIni = filter.fecIni;
    _fecFin = filter.fecFin;
  }

  @override
  Widget build(BuildContext context) {
    if (!_contextReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    ref.listen<OrdenesTrabajoFilter>(_filterProvider, (previous, next) {
      final previousIord = (previous?.iord ?? '').trim();
      final nextIord = (next.iord ?? '').trim();
      if (previousIord.isEmpty ||
          nextIord.isNotEmpty ||
          _iordCtrl.text.trim().toUpperCase() != previousIord.toUpperCase()) {
        return;
      }
      _iordCtrl.clear();
      setState(() => _selectedIords.clear());
    });

    final panelAsync = ref.watch(_panelProvider);
    final panelData = panelAsync.valueOrNull;
    final selectedItem = _findSelected(
      panelData?.items ?? const <OrdenTrabajoItem>[],
    );
    _tryHandleInitialAction(panelData);
    _scheduleFilterCatalogSync(panelData?.roleCode);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: kToolbarHeight,
        leading: IconButton(
          tooltip: 'Regresar',
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back),
        ),
        titleSpacing: 8,
        title: _buildAppBarTitle(selectedItem),
        actions: [
          if (panelData != null && _canAccessViewDetail(panelData))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: TextButton.icon(
                onPressed: _canOpenViewDetailFromAppBar(selectedItem, panelData)
                    ? () =>
                          _openSelectedDetailFromAppBar(selectedItem, panelData)
                    : null,
                style: _appBarActionButtonStyle(),
                icon: const Icon(Icons.info_outline),
                label: const Text('Ver detalle'),
              ),
            ),
          if (panelData != null && _canDownloadExcel(panelData))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: TextButton.icon(
                onPressed: _exportingExcel ? null : _exportExcel,
                style: _appBarActionButtonStyle(),
                icon: _exportingExcel
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: const Text('Descargar Excel'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextButton.icon(
              onPressed: panelData == null
                  ? null
                  : () => _showOpcionesTrabajoDialog(selectedItem, panelData),
              style: _appBarActionButtonStyle(),
              icon: const Icon(Icons.widgets_outlined),
              label: const Text('Opciones de Trabajo'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextButton.icon(
              onPressed: panelData == null
                  ? null
                  : () => _showViewConfigDialog(
                      panelData,
                      _showAsignFilter(panelData.roleCode),
                    ),
              style: _appBarActionButtonStyle(),
              icon: const Icon(Icons.tune),
              label: const Text('Configuracion de Vista'),
            ),
          ),
          IconButton(
            tooltip: 'Refrescar',
            onPressed: _reload,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.navy,
            ),
            icon: const Icon(Icons.refresh),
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
        child: Column(
          children: [
            if (panelAsync.isLoading && panelData != null)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: panelAsync.when(
                skipLoadingOnRefresh: true,
                skipLoadingOnReload: true,
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => _buildPanelLoadError(error),
                data: (panel) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _buildFiltersCard(panel),
                      const SizedBox(height: 8),
                      Expanded(child: _buildTable(panel)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltersCard(OrdenTrabajoPanelResponse panel) {
    final showAsign = _showAsignFilter(panel.roleCode);
    final showOtrosFilter =
        widget.isReportesTaller &&
        panel.roleCode.trim().toUpperCase() == 'JEF_TALLER';
    final flowOptions = panel.flowStatusOptions
        .where((item) => item.value.isNotEmpty)
        .toList(growable: false);
    final laboratorios = panel.laboratorios
        .where((item) => item.id > 0)
        .toList(growable: false);
    final laboratoriosByTipo = _filterLaboratoriosByTipo(
      laboratorios,
      _tipoValue,
      _sucCtrl.text,
    );
    final sucursalItems = _buildSucursalFilterItems(panel);
    final asignadoItems = _buildAsignadoFilterItems();
    final selectedSucValue = _selectedSucursalFilterValue;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filtros del panel',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: _filterFontSize + 1,
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final filtersWrap = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _dropdownField(
                      label: 'Sucursal',
                      value: selectedSucValue,
                      width: 180,
                      items: sucursalItems,
                      onChanged: (value) {
                        final nextSuc = (value ?? '').trim();
                        setState(() {
                          _sucCtrl.text = nextSuc;
                          _asignValue = null;
                          _lastAsignadosSuc = null;
                          final laboratoriosCompatibles =
                              _filterLaboratoriosByTipo(
                                laboratorios,
                                _tipoValue,
                                nextSuc,
                              );
                          final selectedLabId = _parseLaboratorioId(
                            _laboratorioId ?? '',
                          );
                          if (selectedLabId != null &&
                              !laboratoriosCompatibles.any(
                                (item) => item.id == selectedLabId,
                              )) {
                            _laboratorioId = null;
                          }
                        });
                        unawaited(
                          _loadAsignadoOptionsForCurrentSuc(force: true),
                        );
                      },
                    ),
                    _filterField(_iordCtrl, 'IORD', width: 150),
                    _filterField(_idfolCtrl, 'IDFOL', width: 170),
                    _filterField(_clientCtrl, 'Cliente', width: 120),
                    _dropdownField(
                      label: 'Tipo',
                      value: _tipoValue,
                      width: 140,
                      items: const [
                        DropdownMenuItem<String>(
                          value: null,
                          child: Text('Todos'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'TALLADO',
                          child: Text('TALLADO'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'BISELADO',
                          child: Text('BISELADO'),
                        ),
                      ],
                      onChanged: (value) => setState(() {
                        _tipoValue = value;
                        final laboratoriosCompatibles =
                            _filterLaboratoriosByTipo(
                              laboratorios,
                              value,
                              _sucCtrl.text,
                            );
                        final selectedLabId = _parseLaboratorioId(
                          _laboratorioId ?? '',
                        );
                        if (selectedLabId == null) return;
                        if (!laboratoriosCompatibles.any(
                          (item) => item.id == selectedLabId,
                        )) {
                          _laboratorioId = null;
                        }
                      }),
                    ),
                    _dropdownField(
                      label: 'Laboratorio',
                      value: _laboratorioId,
                      width: 220,
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('Todos'),
                        ),
                        ...laboratoriosByTipo.map(
                          (item) => DropdownMenuItem<String>(
                            value: item.id.toString(),
                            child: Text(
                              item.lab.trim().isEmpty
                                  ? item.id.toString()
                                  : item.lab.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _laboratorioId = value),
                    ),
                    _dropdownField(
                      label: 'Est. flujo',
                      value: _estseguValue,
                      width: 170,
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('Todos'),
                        ),
                        ...flowOptions.map((item) {
                          final rawValue = item.value.trim();
                          final itemText = rawValue.toUpperCase() == 'NULL'
                              ? (item.label.trim().isEmpty
                                    ? 'SIN FLUJO'
                                    : item.label.trim())
                              : '$rawValue ${item.label}'.trim();
                          return DropdownMenuItem<String>(
                            value: item.value,
                            child: Text(
                              itemText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }),
                      ],
                      onChanged: (value) =>
                          setState(() => _estseguValue = value),
                    ),
                    if (showOtrosFilter)
                      _dropdownField(
                        label: 'Otros',
                        value:
                            _otrosValue &&
                                panel.otrosOptions.any(
                                  (item) => item.value == '455',
                                )
                            ? '455'
                            : null,
                        width: 170,
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('Todos'),
                          ),
                          ...panel.otrosOptions.map(
                            (item) => DropdownMenuItem<String>(
                              value: item.value,
                              child: Text(
                                item.label.trim().isEmpty
                                    ? 'Otros (${item.value})'
                                    : item.label.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) => setState(
                          () => _otrosValue = value?.trim() == '455',
                        ),
                      ),
                    if (showAsign)
                      _dropdownField(
                        label: 'Asignado',
                        value: _asignValue,
                        width: 220,
                        items: asignadoItems,
                        onChanged: (value) =>
                            setState(() => _asignValue = value),
                      ),
                    _dateChip(
                      label: 'Desde',
                      value: _fecIni,
                      onPick: () => _pickDate(
                        initial: _fecIni,
                        onChange: (d) => setState(() => _fecIni = d),
                      ),
                      onClear: _fecIni == null
                          ? null
                          : () => setState(() => _fecIni = null),
                    ),
                    _dateChip(
                      label: 'Hasta',
                      value: _fecFin,
                      onPick: () => _pickDate(
                        initial: _fecFin,
                        onChange: (d) => setState(() => _fecFin = d),
                      ),
                      onClear: _fecFin == null
                          ? null
                          : () => setState(() => _fecFin = null),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _applyFilters(
                        showAsign: showAsign,
                        showOtros: showOtrosFilter,
                      ),
                      icon: Icon(
                        Icons.search,
                        size: (_filterFontSize + 3).clamp(15.0, 20.0),
                      ),
                      style: ElevatedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.symmetric(
                          horizontal: (14 * _filterScale).clamp(10.0, 22.0),
                          vertical: (10 * _filterScale).clamp(8.0, 14.0),
                        ),
                        textStyle: TextStyle(
                          fontSize: _filterFontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      label: const Text('Aplicar filtros'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _clearFilters,
                      icon: Icon(
                        Icons.clear_all,
                        size: (_filterFontSize + 3).clamp(15.0, 20.0),
                      ),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.symmetric(
                          horizontal: (14 * _filterScale).clamp(10.0, 22.0),
                          vertical: (10 * _filterScale).clamp(8.0, 14.0),
                        ),
                        textStyle: TextStyle(
                          fontSize: _filterFontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      label: const Text('Limpiar filtros'),
                    ),
                  ],
                );
                final paginator = _buildPaginator(
                  panel,
                  asCard: false,
                  fontSize: _filterFontSize,
                );

                if (constraints.maxWidth < 1240) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      filtersWrap,
                      const SizedBox(height: 10),
                      Align(alignment: Alignment.centerRight, child: paginator),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: filtersWrap),
                    const SizedBox(width: 12),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: paginator,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBarTitle(OrdenTrabajoItem? selected) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _panelTitle(),
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          _selectionStatusText(selected),
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  String _panelTitle() {
    if (widget.isReportesTaller) return 'Reportes de Taller';
    switch (widget.panelMode) {
      case OrdenesTrabajoPanelMode.estado:
        return 'Consulta Estado de ORDs';
      case OrdenesTrabajoPanelMode.anulados:
        return 'Ordenes de Trabajo Anuladas';
      case OrdenesTrabajoPanelMode.entregadas:
        return 'Ordenes de Trabajo Entregadas';
      case OrdenesTrabajoPanelMode.operativo:
        return 'Ordenes de Trabajo';
    }
  }

  ButtonStyle _appBarActionButtonStyle() {
    return TextButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.navy,
      disabledBackgroundColor: Colors.white24,
      disabledForegroundColor: Colors.white70,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  void _tryHandleInitialAction(OrdenTrabajoPanelResponse? panel) {
    final initialAction = widget.initialAction;
    if (_initialActionHandled ||
        !_contextReady ||
        panel == null ||
        initialAction == null ||
        widget.panelMode != OrdenesTrabajoPanelMode.operativo) {
      return;
    }

    _initialActionHandled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!_canLaunchInitialAction(initialAction, panel)) {
        _showError(
          'Tu usuario no tiene acceso a la opcion ${_initialActionLabel(initialAction)}.',
        );
        return;
      }

      switch (initialAction) {
        case OrdenesTrabajoInitialAction.enviar:
          await _showEnviarRelacionDialog();
          break;
        case OrdenesTrabajoInitialAction.asignar:
          await _showAsignarRelacionDialog();
          break;
        case OrdenesTrabajoInitialAction.trabajoTerminado:
          await _showTrabajoTerminadoRelacionDialog();
          break;
        case OrdenesTrabajoInitialAction.regresarTienda:
          await _showRegresarTiendaRelacionDialog();
          break;
        case OrdenesTrabajoInitialAction.recibir:
          await _showRecibirRelacionDialog();
          break;
        case OrdenesTrabajoInitialAction.entregar:
          await _showEntregarRelacionDialog();
          break;
      }
    });
  }

  bool _canLaunchInitialAction(
    OrdenesTrabajoInitialAction action,
    OrdenTrabajoPanelResponse panel,
  ) {
    if (_isAdmin) return true;
    final allowedActions = panel.allowedActions;
    switch (action) {
      case OrdenesTrabajoInitialAction.enviar:
        return allowedActions.contains('ENVIAR');
      case OrdenesTrabajoInitialAction.asignar:
        return allowedActions.contains('ASIGNAR');
      case OrdenesTrabajoInitialAction.trabajoTerminado:
        return allowedActions.contains('TRABAJO_TERMINADO');
      case OrdenesTrabajoInitialAction.regresarTienda:
        return allowedActions.contains('REGRESAR_TIENDA');
      case OrdenesTrabajoInitialAction.recibir:
        return allowedActions.contains('SCAN_RECIBIR');
      case OrdenesTrabajoInitialAction.entregar:
        return allowedActions.contains('SCAN_ENTREGAR');
    }
  }

  String _initialActionLabel(OrdenesTrabajoInitialAction action) {
    switch (action) {
      case OrdenesTrabajoInitialAction.enviar:
        return 'Enviar a taller';
      case OrdenesTrabajoInitialAction.asignar:
        return 'Asignar a colaborador';
      case OrdenesTrabajoInitialAction.trabajoTerminado:
        return 'Trabajo terminado';
      case OrdenesTrabajoInitialAction.regresarTienda:
        return 'Recibir en tienda';
      case OrdenesTrabajoInitialAction.recibir:
        return 'Recibir en taller';
      case OrdenesTrabajoInitialAction.entregar:
        return 'Entregar a cliente';
    }
  }

  List<_OrdenTrabajoToolbarAction> _buildToolbarActions(
    OrdenTrabajoItem? selected,
    OrdenTrabajoPanelResponse? panel,
  ) {
    final selectedCount = _selectedIords.length;
    final hasSelection = selectedCount > 0;
    final hasSingleSelection = selectedCount == 1 && selected != null;
    final allowedActions = panel?.allowedActions ?? const <String>{};
    final roleCode = panel?.roleCode.trim().toUpperCase();
    final usesAnalistaOrdActions =
        roleCode == 'ANALISTA_ORD' || roleCode == 'CONTROL_CALIDAD';
    bool can(String action) => usesAnalistaOrdActions
        ? allowedActions.contains(action)
        : _isAdmin || allowedActions.contains(action);
    final actions = <_OrdenTrabajoToolbarAction>[];

    void addAction({
      required String action,
      required String label,
      required IconData icon,
      required bool requiresSelection,
      bool requiresSingleSelection = false,
      required VoidCallback onPressed,
    }) {
      if (!can(action)) return;
      final enabled =
          (!requiresSelection || hasSelection) &&
          (!requiresSingleSelection || hasSingleSelection);
      actions.add(
        _OrdenTrabajoToolbarAction(
          label: label,
          icon: icon,
          enabled: enabled,
          onPressed: onPressed,
        ),
      );
    }

    if (widget.panelMode == OrdenesTrabajoPanelMode.anulados ||
        widget.panelMode == OrdenesTrabajoPanelMode.estado) {
      return actions;
    }

    if (widget.panelMode == OrdenesTrabajoPanelMode.entregadas) {
      return actions;
    }

    addAction(
      action: 'AUTORIZAR',
      label: 'AUTORIZAR',
      icon: Icons.verified,
      requiresSelection: true,
      onPressed: _doAutorizarSeleccion,
    );
    addAction(
      action: 'ANULAR',
      label: 'ANULAR',
      icon: Icons.cancel_outlined,
      requiresSelection: true,
      onPressed: _doAnularSeleccion,
    );
    addAction(
      action: 'ENVIAR',
      label: hasSelection ? 'ENVIAR A TALLER Sel.' : 'ENVIAR A TALLER',
      icon: Icons.outbound,
      requiresSelection: false,
      onPressed: _doEnviar,
    );
    addAction(
      action: 'ASIGNAR',
      label: hasSelection ? 'ASIGNAR A COLAB. Sel.' : 'ASIGNAR A COLABORADOR',
      icon: Icons.assignment_ind,
      requiresSelection: false,
      onPressed: _doAsignar,
    );
    addAction(
      action: 'TRABAJO_TERMINADO',
      label: hasSelection ? 'TRABAJO TERMINADO Sel.' : 'TRABAJO TERMINADO',
      icon: Icons.task_alt,
      requiresSelection: false,
      onPressed: _doTrabajoTerminado,
    );
    addAction(
      action: 'REGRESAR_INCIDENCIA',
      label: hasSelection ? 'INCIDENCIA Sel.' : 'Regresar incidencia',
      icon: Icons.report_problem_outlined,
      requiresSelection: false,
      onPressed: _doRegresarIncidencia,
    );
    addAction(
      action: 'REGRESAR_TIENDA',
      label: hasSelection ? 'RECIBIR EN TIENDA Sel.' : 'RECIBIR EN TIENDA',
      icon: Icons.storefront_outlined,
      requiresSelection: false,
      onPressed: _doRegresarTienda,
    );
    addAction(
      action: 'ASIGNAR_LABORATORIO',
      label: 'Asignar laboratorio',
      icon: Icons.science_outlined,
      requiresSelection: true,
      onPressed: _doAsignarLaboratorio,
    );
    addAction(
      action: 'SCAN_RECIBIR',
      label: hasSelection ? 'RECIBIR EN TALLER Sel.' : 'RECIBIR EN TALLER',
      icon: Icons.qr_code_scanner,
      requiresSelection: false,
      onPressed: _doScanRecibir,
    );
    addAction(
      action: 'SCAN_ENTREGAR',
      label: hasSelection ? 'ENTREGAR A CLIENTE Sel.' : 'ENTREGAR A CLIENTE',
      icon: Icons.qr_code,
      requiresSelection: false,
      onPressed: _doScanEntregar,
    );
    if ((_isAdmin || can('IMPRIMIR_ETIQUETA')) && panel != null) {
      actions.add(
        _OrdenTrabajoToolbarAction(
          label: 'Imprimir etiqueta',
          icon: Icons.print,
          enabled: hasSelection,
          onPressed: () => _printEtiquetasSeleccion(panel),
        ),
      );
    }

    return actions;
  }

  bool _canAccessViewDetail(OrdenTrabajoPanelResponse panel) {
    return _isAdmin || panel.allowedActions.contains('VER_DETALLE');
  }

  bool _canDownloadExcel(OrdenTrabajoPanelResponse panel) {
    final roleCode = panel.roleCode.trim().toUpperCase();
    return roleCode == 'JEF_TALLER' ||
        (widget.isReportesTaller &&
            (roleCode == 'ANALISTA_ORD' || roleCode == 'CONTROL_CALIDAD'));
  }

  bool _canOpenViewDetailFromAppBar(
    OrdenTrabajoItem? selected,
    OrdenTrabajoPanelResponse? panel,
  ) {
    if (panel == null || !_canAccessViewDetail(panel)) return false;
    return _selectedIords.length == 1 && selected != null;
  }

  String _viewDetailSelectionHint() {
    if (widget.panelMode == OrdenesTrabajoPanelMode.estado) {
      return 'Selecciona una ORD para consultar detalle.';
    }
    if (widget.panelMode == OrdenesTrabajoPanelMode.anulados) {
      return 'Selecciona una ORD anulada para ver detalle.';
    }
    if (widget.panelMode == OrdenesTrabajoPanelMode.entregadas) {
      return 'Selecciona una ORD entregada para ver detalle.';
    }
    return 'Selecciona una sola ORD para ver detalle.';
  }

  void _openSelectedDetailFromAppBar(
    OrdenTrabajoItem? selected,
    OrdenTrabajoPanelResponse? panel,
  ) {
    if (panel == null) return;
    if (!_canAccessViewDetail(panel)) {
      _showError('Tu usuario no tiene permiso para ver detalle.');
      return;
    }
    if (_selectedIords.length != 1 || selected == null) {
      _showError(_viewDetailSelectionHint());
      return;
    }
    _showDetail(selected.iord, panel);
  }

  Future<void> _showOpcionesTrabajoDialog(
    OrdenTrabajoItem? selected,
    OrdenTrabajoPanelResponse? panel,
  ) async {
    final actions = _buildToolbarActions(selected, panel);
    if (!mounted || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Opciones de Trabajo'),
        content: SizedBox(
          width: 760,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selectionStatusText(selected),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              if (actions.isEmpty)
                const Text('Sin acciones disponibles para este panel o rol.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: actions
                      .map(
                        (action) => _actionButton(
                          label: action.label,
                          icon: action.icon,
                          enabled: action.enabled,
                          onPressed: action.enabled
                              ? () {
                                  Navigator.of(dialogContext).pop();
                                  action.onPressed();
                                }
                              : null,
                        ),
                      )
                      .toList(growable: false),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  String _selectionStatusText(OrdenTrabajoItem? selected) {
    if (widget.isReportesTaller) {
      return 'Consulta y seguimiento de órdenes del taller';
    }
    final selectedCount = _selectedIords.length;
    final relatedCount = ref.watch(ordenesTrabajoEnviarRelacionProvider).length;
    if (selectedCount > 0) {
      if (selectedCount == 1) {
        return 'ORD seleccionada: ${selected?.iord ?? ''}';
      }
      return '$selectedCount ORDs seleccionadas';
    }
    if (relatedCount > 0) {
      return 'Sin selección en grilla. ORDs relacionadas: $relatedCount';
    }
    return 'Sin selección en grilla. Usa Enviar para digitar o escanear ORDs';
  }

  Widget _buildTable(OrdenTrabajoPanelResponse panel) {
    final currentFilter = ref.watch(_filterProvider);
    final selectedFlow = currentFilter.estsegu?.trim();
    final showFullFlowHistory =
        !widget.isReportesTaller &&
        widget.panelMode == OrdenesTrabajoPanelMode.estado &&
        panel.showFlowHistoryDetails &&
        selectedFlow != null &&
        selectedFlow.isNotEmpty;
    final visibleItems =
        (widget.panelMode == OrdenesTrabajoPanelMode.estado ||
                widget.isReportesTaller) &&
            selectedFlow != null &&
            selectedFlow.isNotEmpty &&
            !showFullFlowHistory
        ? panel.items
              .where((row) {
                if (selectedFlow.toUpperCase() == 'NULL') {
                  return row.estsegu.trim().isEmpty;
                }
                final selectedCode = double.tryParse(selectedFlow);
                final rowCode = double.tryParse(row.estsegu.trim());
                return selectedCode != null &&
                    rowCode != null &&
                    (selectedCode - rowCode).abs() <= 0.0001;
              })
              .toList(growable: false)
        : panel.items;
    final showAnulacionMotivo =
        widget.isReportesTaller &&
        <String>{
          'ANALISTA_ORD',
          'CONTROL_CALIDAD',
        }.contains(panel.roleCode.trim().toUpperCase()) &&
        _isAnuladaFlow(currentFilter.estsegu);
    final showOtrosCosts =
        widget.isReportesTaller &&
        panel.roleCode.trim().toUpperCase() == 'JEF_TALLER' &&
        currentFilter.otros;
    final showOtrosMermaResponsible = showOtrosCosts;
    final showFlow10ServiceCost =
        widget.isReportesTaller &&
        panel.roleCode.trim().toUpperCase() == 'JEF_TALLER' &&
        !currentFilter.otros &&
        double.tryParse(selectedFlow ?? '') == 10;
    final showFlow10MaterialCost =
        widget.isReportesTaller &&
        panel.roleCode.trim().toUpperCase() == 'JEF_TALLER' &&
        !currentFilter.otros &&
        double.tryParse(selectedFlow ?? '') == 10;
    final showFlowMovementActor =
        !widget.isReportesTaller &&
        widget.panelMode == OrdenesTrabajoPanelMode.estado &&
        panel.showFlowHistoryDetails &&
        selectedFlow != null &&
        selectedFlow.isNotEmpty;
    final showFlowDuration =
        showFlowMovementActor &&
        selectedFlow != null &&
        selectedFlow.isNotEmpty;
    final compactJefeEstadoTable = showFlowMovementActor;
    final compactInventoryTable =
        !widget.isReportesTaller &&
        widget.panelMode == OrdenesTrabajoPanelMode.operativo &&
        <String>{
          'INVJEF',
          'SUPDEINV',
        }.contains(panel.roleCode.trim().toUpperCase());
    final singleSelectInventoryTable =
        compactInventoryTable &&
        panel.roleCode.trim().toUpperCase() == 'INVJEF';
    final deferMessage = _deferredLoadMessage(currentFilter);
    if (deferMessage != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(deferMessage),
        ),
      );
    }
    if (visibleItems.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('Sin resultados para los filtros actuales.'),
        ),
      );
    }

    final showAsign = _showAsignFilter(panel.roleCode);
    final allSelected =
        visibleItems.isNotEmpty &&
        visibleItems.every((row) => _selectedIords.contains(row.iord));
    final someSelected =
        !allSelected &&
        visibleItems.any((row) => _selectedIords.contains(row.iord));
    final headingFontSize = (_tableFontSize + 0.3).clamp(11.0, 20.0);
    final autoWidths = _computeAutoColumnWidths(
      panel,
      showAsign: showAsign,
      showFlowMovementActor: showFlowMovementActor,
      showFlowDuration: showFlowDuration,
      fitContent: compactJefeEstadoTable || compactInventoryTable,
    );
    double widthFor(String key) {
      if (compactJefeEstadoTable || compactInventoryTable) {
        if (key == 'TIEMPO_POR_FLUJO') return 120;
        final contentWidth = autoWidths[key] ?? 90;
        if (compactInventoryTable) return contentWidth;
        final configured = _columnWidths[key];
        if (configured == null) return contentWidth;
        final configuredWidth =
            configured *
            (_tableFontSize / _columnWidthsFontRef.clamp(8.0, 60.0));
        return configuredWidth > contentWidth ? configuredWidth : contentWidth;
      }
      final resolved = _resolvedColumnWidth(key, autoWidths);
      return resolved;
    }

    final rowMaxLines = compactJefeEstadoTable || compactInventoryTable
        ? 1
        : _estimateRowMaxLines(
            panel,
            showAsign: showAsign,
            showFlowMovementActor: showFlowMovementActor,
            showFlowDuration: showFlowDuration,
            showOtrosMermaResponsible: showOtrosMermaResponsible,
            widthFor: widthFor,
          );
    final dataRowHeight = compactInventoryTable
        ? 48.0
        : _rowHeightForContent(rowMaxLines);
    final headingRowHeight = compactInventoryTable
        ? 56.0
        : _scaledTableHeight(34 + (_tableFontSize * 0.8));

    final columns = <DataColumn>[
      if (!singleSelectInventoryTable)
        DataColumn(
          label: SizedBox(
            width: 28,
            child: Checkbox(
              tristate: true,
              value: allSelected ? true : (someSelected ? null : false),
              onChanged: (_) => _toggleSelectAll(visibleItems),
            ),
          ),
        ),
      _tableDataColumn('SUC', widthFor('SUC')),
      _tableDataColumn('TIPO', widthFor('TIPO')),
      _tableDataColumn('OPV', widthFor('OPV')),
      _tableDataColumn('LABORATORIO', widthFor('LABORATORIO')),
      _tableDataColumn('IORD', widthFor('IORD')),
      _tableDataColumn('CLIENTE', widthFor('CLIENTE')),
      _tableDataColumn('DESCRIPCION', widthFor('DESCRIPCION')),
      if (_showServiceColumn)
        _tableDataColumn('SERVICIO', widthFor('SERVICIO')),
      _tableDataColumn('CTD', widthFor('CTD'), textAlign: TextAlign.center),
      if (widget.isReportesTaller)
        _tableDataColumn(
          'PRECIO_COBRADO',
          widthFor('PRECIO_COBRADO'),
          textAlign: TextAlign.center,
        ),
      if (showOtrosCosts)
        _tableDataColumn(
          'COSTO_ARTICULO',
          widthFor('COSTO_ARTICULO'),
          textAlign: TextAlign.center,
        ),
      if (showFlow10MaterialCost)
        _tableDataColumn(
          'COSTO_MATERIAL',
          widthFor('COSTO_MATERIAL'),
          textAlign: TextAlign.center,
        ),
      if (showOtrosCosts || showFlow10ServiceCost)
        _tableDataColumn(
          'COSTO_SERVICIO',
          widthFor('COSTO_SERVICIO'),
          textAlign: TextAlign.center,
        ),
      if (showOtrosMermaResponsible)
        _tableDataColumn('RESPONSABLE_MERMA', widthFor('RESPONSABLE_MERMA')),
      if (showAnulacionMotivo) _tableDataColumn('MOTIVO', widthFor('MOTIVO')),
      _tableDataColumn('FLUJO', widthFor('FLUJO')),
      if (showFlowDuration)
        _tableDataColumn('TIEMPO_POR_FLUJO', widthFor('TIEMPO_POR_FLUJO')),
      if (showFlowMovementActor)
        _tableDataColumn('QUIEN_REALIZO', widthFor('QUIEN_REALIZO')),
      if (showAsign) _tableDataColumn('ASIGNADO', widthFor('ASIGNADO')),
      _tableDataColumn('F_SOL', widthFor('F_SOL')),
      _tableDataColumn('F_ENT', widthFor('F_ENT')),
    ];

    final dataTable = DataTable(
      showCheckboxColumn: singleSelectInventoryTable,
      horizontalMargin: compactInventoryTable ? 12 : 2,
      checkboxHorizontalMargin: compactInventoryTable ? 8 : 2,
      columnSpacing: compactInventoryTable
          ? 20
          : compactJefeEstadoTable
          ? 4
          : widget.isReportesTaller
          ? 8
          : 0,
      headingRowHeight: headingRowHeight,
      dataRowMinHeight: dataRowHeight,
      dataRowMaxHeight: dataRowHeight,
      headingTextStyle: TextStyle(
        fontWeight: compactInventoryTable ? FontWeight.w500 : FontWeight.w700,
        fontSize: compactInventoryTable ? _tableFontSize : headingFontSize,
        color: Colors.black87,
      ),
      dataTextStyle: TextStyle(
        fontSize: compactInventoryTable ? _tableFontSize - 0.5 : _tableFontSize,
        color: Colors.black87,
      ),
      columns: columns,
      rows: visibleItems
          .map((row) {
            final selected = _selectedIords.contains(row.iord);
            final flowDuration = showFullFlowHistory
                ? row.raw['TIEMPO_FLUJO']?.toString() ?? 'Sin historial'
                : row.raw['TIEMPO_POR_FLUJO']?.toString() ?? 'Sin historial';
            final labDesc = _resolveLaboratorioDescripcion(
              row.labor,
              panel.laboratorios,
            );
            final cells = <DataCell>[
              if (!singleSelectInventoryTable)
                DataCell(
                  Checkbox(
                    value: selected,
                    onChanged: (checked) {
                      _toggleRowSelection(row.iord, checked ?? false);
                    },
                  ),
                ),
              DataCell(_tableCellText(row.suc, width: widthFor('SUC'))),
              DataCell(_tableCellText(row.tipo, width: widthFor('TIPO'))),
              DataCell(
                _tableCellText(
                  row.opv,
                  width: widthFor('OPV'),
                  maxLines: rowMaxLines,
                ),
              ),
              DataCell(
                _tableCellText(
                  labDesc,
                  width: widthFor('LABORATORIO'),
                  maxLines: rowMaxLines,
                ),
              ),
              DataCell(_tableCellText(row.iord, width: widthFor('IORD'))),
              DataCell(
                _tableCellText(
                  '${row.clien} ${row.ncliente}'.trim(),
                  width: widthFor('CLIENTE'),
                  maxLines: rowMaxLines,
                ),
              ),
              DataCell(
                _tableCellText(
                  row.descArt,
                  width: widthFor('DESCRIPCION'),
                  maxLines: rowMaxLines,
                ),
              ),
              if (_showServiceColumn)
                DataCell(
                  _tableCellText(
                    _columnValueText(panel, row, 'SERVICIO'),
                    width: widthFor('SERVICIO'),
                    maxLines: rowMaxLines,
                  ),
                ),
              DataCell(
                _tableCellText(
                  _money(row.ctd),
                  width: widthFor('CTD'),
                  textAlign: TextAlign.center,
                ),
              ),
              if (widget.isReportesTaller)
                DataCell(
                  _tableCellText(
                    _moneyOrDash(_toNum(row.raw['PRECIO_COBRADO'])),
                    width: widthFor('PRECIO_COBRADO'),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (showOtrosCosts)
                DataCell(
                  _tableCellText(
                    _money(_toNum(row.raw['COSTO_ARTICULO']) ?? 0),
                    width: widthFor('COSTO_ARTICULO'),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (showFlow10MaterialCost)
                DataCell(
                  _tableCellText(
                    _moneyOrDash(_toNum(row.raw['COSTO_MATERIAL'])),
                    width: widthFor('COSTO_MATERIAL'),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (showOtrosCosts || showFlow10ServiceCost)
                DataCell(
                  _tableCellText(
                    showFlow10ServiceCost
                        ? _moneyOrDash(_toNum(row.raw['COSTO_SERVICIO']))
                        : _money(_toNum(row.raw['COSTO_SERVICIO']) ?? 0),
                    width: widthFor('COSTO_SERVICIO'),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (showOtrosMermaResponsible)
                DataCell(
                  _tableCellText(
                    row.raw['RESPONSABLE_MERMA']?.toString() ??
                        'Sin colaborador asignado',
                    width: widthFor('RESPONSABLE_MERMA'),
                    maxLines: rowMaxLines,
                  ),
                ),
              if (showAnulacionMotivo)
                DataCell(
                  _tableCellText(
                    row.motivo,
                    width: widthFor('MOTIVO'),
                    maxLines: rowMaxLines,
                  ),
                ),
              DataCell(
                _tableCellText(
                  _flowDescripcion(row.estsegu, row.estseguDesc),
                  width: widthFor('FLUJO'),
                  maxLines: rowMaxLines,
                ),
              ),
              if (showFlowDuration)
                DataCell(
                  Tooltip(
                    message: flowDuration,
                    child: _tableCellText(
                      flowDuration,
                      width: widthFor('TIEMPO_POR_FLUJO'),
                      maxLines: rowMaxLines,
                    ),
                  ),
                ),
              if (showFlowMovementActor)
                DataCell(
                  _tableCellText(
                    row.raw['QUIEN_REALIZO']?.toString() ?? 'Sin registro',
                    width: widthFor('QUIEN_REALIZO'),
                    maxLines: rowMaxLines,
                  ),
                ),
              if (showAsign)
                DataCell(
                  _tableCellText(
                    row.asign,
                    width: widthFor('ASIGNADO'),
                    maxLines: rowMaxLines,
                  ),
                ),
              DataCell(
                _tableCellText(_fmtDate(row.fcns), width: widthFor('F_SOL')),
              ),
              DataCell(
                _tableCellText(_fmtDate(row.fcnm), width: widthFor('F_ENT')),
              ),
            ];

            return DataRow(
              selected: selected,
              onSelectChanged: (value) {
                if (singleSelectInventoryTable) {
                  _selectSingleInventoryOrd(row.iord, value ?? false);
                } else {
                  _toggleRowSelection(row.iord, !selected);
                }
              },
              cells: cells,
            );
          })
          .toList(growable: false),
    );

    return Card(
      elevation: 0,
      child: SelectionArea(
        child: SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: dataTable,
          ),
        ),
      ),
    );
  }

  Widget _buildPaginator(
    OrdenTrabajoPanelResponse panel, {
    bool asCard = true,
    double? fontSize,
  }) {
    final totalPages = panel.pageSize <= 0
        ? 1
        : ((panel.total + panel.pageSize - 1) / panel.pageSize).ceil().clamp(
            1,
            999999,
          );
    final textSize = (fontSize ?? _filterFontSize).clamp(11.0, 18.0);
    final iconSize = (textSize + 6).clamp(16.0, 22.0);

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final navButtons = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Pagina anterior',
              visualDensity: VisualDensity.compact,
              iconSize: iconSize,
              onPressed: panel.page > 1
                  ? () => _changePage(panel.page - 1)
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Pagina siguiente',
              visualDensity: VisualDensity.compact,
              iconSize: iconSize,
              onPressed: panel.page < totalPages
                  ? () => _changePage(panel.page + 1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        );
        final summary = Text(
          'Total: ${panel.total} | Pagina ${panel.page} de $totalPages',
          style: TextStyle(fontSize: textSize, fontWeight: FontWeight.w600),
        );

        if (constraints.maxWidth < 680) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [summary, const SizedBox(height: 2), navButtons],
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [summary, const SizedBox(width: 8), navButtons],
        );
      },
    );

    if (!asCard) return content;

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: content,
      ),
    );
  }

  double get _filterScale {
    final scale = _filterFontSize / 13;
    if (scale < 0.85) return 0.85;
    if (scale > 1.55) return 1.55;
    return scale;
  }

  double get _tableScale {
    final scale = _tableFontSize / 13;
    if (scale < 0.85) return 0.85;
    if (scale > 1.6) return 1.6;
    return scale;
  }

  double _scaledTableHeight(double base) {
    final scaled = base * _tableScale;
    final min = base * 0.9;
    final max = base * 1.6;
    return scaled.clamp(min, max).toDouble();
  }

  double _resolvedColumnWidth(String key, Map<String, double> autoWidths) {
    final configured = _columnWidths[key];
    final fallback = autoWidths[key] ?? _defaultColumnWidths[key] ?? 90;
    final min = _columnMinWidth(key);
    final max = _columnMaxWidth(key);
    final width = configured == null
        ? fallback
        : configured * (_tableFontSize / _columnWidthsFontRef.clamp(8.0, 60.0));
    return width.clamp(min, max).toDouble();
  }

  List<String> _columnConfigKeys(
    bool showAsign, {
    bool showFlowMovementActor = false,
    bool showFlowDuration = false,
  }) {
    final keys = <String>[
      'SUC',
      'TIPO',
      'OPV',
      'LABORATORIO',
      'IORD',
      'CLIENTE',
      'DESCRIPCION',
      if (_showServiceColumn) 'SERVICIO',
      'CTD',
      'FLUJO',
      'F_SOL',
      'F_ENT',
    ];
    if (widget.isReportesTaller) {
      keys.insert(8, 'COSTO_ARTICULO');
      keys.insert(9, 'PRECIO_COBRADO');
      keys.insert(10, 'COSTO_MATERIAL');
      keys.insert(11, 'COSTO_SERVICIO');
      keys.add('RESPONSABLE_MERMA');
    }
    if (showFlowDuration) {
      keys.insert(keys.indexOf('FLUJO') + 1, 'TIEMPO_POR_FLUJO');
    }
    if (showFlowMovementActor) {
      final actorIndex = keys.contains('TIEMPO_POR_FLUJO')
          ? keys.indexOf('TIEMPO_POR_FLUJO') + 1
          : keys.indexOf('FLUJO') + 1;
      keys.insert(actorIndex, 'QUIEN_REALIZO');
    }
    if (showAsign) {
      keys.insert(widget.isReportesTaller ? 12 : 8, 'ASIGNADO');
    }
    return keys;
  }

  double _columnMinWidth(String key) {
    final compact = (40 + (_tableFontSize * 2.4)).clamp(42.0, 96.0).toDouble();
    switch (key) {
      case 'DESCRIPCION':
        return compact + 40;
      case 'CLIENTE':
      case 'OPV':
      case 'LABORATORIO':
        return compact + 28;
      case 'TIEMPO_POR_FLUJO':
        return 120;
      default:
        return compact;
    }
  }

  double _columnMaxWidth(String key) {
    switch (key) {
      case 'DESCRIPCION':
        return 460;
      case 'CLIENTE':
        return 360;
      case 'OPV':
        return 240;
      case 'LABORATORIO':
        return 260;
      case 'FLUJO':
        return 240;
      case 'TIEMPO_POR_FLUJO':
        return 120;
      case 'QUIEN_REALIZO':
        return 280;
      case 'RESPONSABLE_MERMA':
        return 320;
      default:
        return 220;
    }
  }

  Map<String, double> _computeAutoColumnWidths(
    OrdenTrabajoPanelResponse panel, {
    required bool showAsign,
    bool showFlowMovementActor = false,
    bool showFlowDuration = false,
    bool fitContent = false,
  }) {
    final keys = _columnConfigKeys(
      showAsign,
      showFlowMovementActor: showFlowMovementActor,
      showFlowDuration: showFlowDuration,
    );
    final widths = <String, double>{};
    final charPx = (_tableFontSize * 0.56) + 1.5;
    final textDirection = Directionality.of(context);

    for (final key in keys) {
      var maxLen = (_columnTitles[key] ?? key).length;
      var maxTextWidth = 0.0;
      for (final row in panel.items) {
        final text = _columnValueText(panel, row, key);
        final len = text.trim().isEmpty ? 1 : text.length;
        if (len > maxLen) maxLen = len;
        if (fitContent) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: TextStyle(fontSize: _tableFontSize),
            ),
            textDirection: textDirection,
            maxLines: 1,
          )..layout();
          if (painter.width > maxTextWidth) maxTextWidth = painter.width;
        }
      }
      final raw = (maxLen * charPx) + 12;
      if (fitContent) {
        final title = key == 'FLUJO' && showFlowMovementActor
            ? ((ref.read(_filterProvider).estsegu ?? '').trim().isNotEmpty
                  ? 'Flujo recorrido'
                  : 'Flujo actual')
            : (_columnTitles[key] ?? key);
        final titlePainter = TextPainter(
          text: TextSpan(
            text: title,
            style: TextStyle(
              fontSize: _tableFontSize + 0.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: textDirection,
          maxLines: 1,
        )..layout();
        final measured =
            (maxTextWidth > titlePainter.width
                ? maxTextWidth
                : titlePainter.width) +
            12;
        widths[key] = measured > _columnMinWidth(key)
            ? measured
            : _columnMinWidth(key);
      } else {
        widths[key] = raw
            .clamp(_columnMinWidth(key), _columnMaxWidth(key))
            .toDouble();
      }
    }

    return widths;
  }

  String _columnValueText(
    OrdenTrabajoPanelResponse panel,
    OrdenTrabajoItem row,
    String key,
  ) {
    switch (key) {
      case 'SUC':
        return row.suc;
      case 'TIPO':
        return row.tipo;
      case 'OPV':
        return row.opv;
      case 'LABORATORIO':
        return _resolveLaboratorioDescripcion(row.labor, panel.laboratorios);
      case 'IORD':
        return row.iord;
      case 'CLIENTE':
        return '${row.clien} ${row.ncliente}'.trim();
      case 'DESCRIPCION':
        return row.descArt;
      case 'SERVICIO':
        return widget.isReportesTaller
            ? row.raw['SERVICIO']?.toString() ?? '-'
            : _servicioCobrado(row);
      case 'CTD':
        return _money(row.ctd);
      case 'COSTO_ARTICULO':
        return _money(_toNum(row.raw['COSTO_ARTICULO']) ?? 0);
      case 'PRECIO_COBRADO':
        return _moneyOrDash(_toNum(row.raw['PRECIO_COBRADO']));
      case 'COSTO_MATERIAL':
        return _moneyOrDash(_toNum(row.raw['COSTO_MATERIAL']));
      case 'COSTO_SERVICIO':
        return _money(_toNum(row.raw['COSTO_SERVICIO']) ?? 0);
      case 'RESPONSABLE_MERMA':
        return row.raw['RESPONSABLE_MERMA']?.toString() ??
            'Sin colaborador asignado';
      case 'FLUJO':
        return _flowDescripcion(row.estsegu, row.estseguDesc);
      case 'TIEMPO_POR_FLUJO':
        return row.raw['TIEMPO_POR_FLUJO']?.toString() ?? 'Sin historial';
      case 'QUIEN_REALIZO':
        return row.raw['QUIEN_REALIZO']?.toString() ?? 'Sin registro';
      case 'ASIGNADO':
        return row.asign;
      case 'F_SOL':
        return _fmtDate(row.fcns);
      case 'F_ENT':
        return _fmtDate(row.fcnm);
      default:
        return '';
    }
  }

  String _servicioCobrado(OrdenTrabajoItem row) {
    String normalize(Object? value) => (value?.toString() ?? '')
        .toUpperCase()
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E')
        .replaceAll('Í', 'I')
        .replaceAll('Ó', 'O')
        .replaceAll('Ú', 'U')
        .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
        .trim();

    final description = normalize(row.descArt);
    final orderInfo = normalize([row.tipo, row.raw['MAT']].join(' '));
    final identifiedInfo = '$description $orderInfo';
    final hasPoly = RegExp(
      r'\bPOLY\b|\bPOLI\b|POLICARB',
    ).hasMatch(identifiedInfo);
    final hasCr39 = RegExp(r'CR\s*39|CR39').hasMatch(identifiedInfo);
    final hasHiIndex = RegExp(r'HI\s*INDEX|HIINDEX').hasMatch(identifiedInfo);
    final material = hasPoly
        ? 'POLY'
        : (hasCr39 || hasHiIndex ? 'CR-39/HI INDEX' : '');
    final style = RegExp(r'3\s*PIEZ|BISEL\s*0?3|\b3P\b').hasMatch(description)
        ? '3 PIEZAS'
        : description.contains('RANUR')
        ? 'RANURADO'
        : 'COMPLETO';

    final standaloneServices = <String>[
      if (description.contains('ENTINT')) 'ENTINTADO',
      if (description.contains('FACET')) 'FACETADO',
      if (description.contains('PLAQUET')) 'PLAQUETA',
      if (description.contains('TORNIL')) 'TORNILLO',
      if (description.contains('AJUST')) 'AJUSTE',
      if (description.contains('GRAPA')) 'GRAPA',
    ];
    final hasMainServiceDescription =
        description.contains('BISEL') ||
        description.contains('TALLAD') ||
        description.contains('BLUE RAY') ||
        description.contains('BLUERAY') ||
        description.contains('POLARIZ');
    if (standaloneServices.isNotEmpty && !hasMainServiceDescription) {
      return standaloneServices.join(', ');
    }

    final isRebisel = RegExp(r'RE\s*BISEL').hasMatch(identifiedInfo);
    final isBisel =
        description.contains('BISEL') ||
        row.tipo.trim().toUpperCase() == 'BISELADO';
    final isTallado =
        row.tipo.trim().toUpperCase() == 'TALLADO' ||
        description.contains('TALLAD');
    String? primaryService;

    if (isRebisel) {
      final rebiselStyle = style == 'RANURADO' ? 'RANURADO' : 'COMPLETO';
      primaryService =
          'REBISEL $rebiselStyle${material.isEmpty ? '' : ' $material'}';
    } else if (isBisel) {
      primaryService = material == 'POLY'
          ? (style == '3 PIEZAS' ? 'BISEL 3 PIEZAS POLY' : 'BISEL POLY $style')
          : 'BISEL $style${material.isEmpty ? '' : ' $material'}';
    } else if (isTallado) {
      final hasBlueRay =
          identifiedInfo.contains('BLUE RAY') ||
          identifiedInfo.contains('BLUERAY');
      final hasPolarized = identifiedInfo.contains('POLARIZ');
      if (hasPoly && hasBlueRay) {
        primaryService = 'TALLADO POLY BLUE RAY';
      } else if (hasBlueRay || hasPolarized) {
        primaryService = 'TALLADO BLUE RAY/POLARIZADO';
      } else if (hasPoly) {
        primaryService = 'TALLADO POLY';
      } else if (hasCr39 || hasHiIndex) {
        primaryService = 'TALLADO CR-39/HI INDEX';
      } else {
        primaryService = 'TALLADO';
      }
    }

    final services = <String>[
      if (primaryService != null) primaryService,
      ...standaloneServices,
    ];
    return services.isEmpty ? '-' : services.join(', ');
  }

  int _estimateRowMaxLines(
    OrdenTrabajoPanelResponse panel, {
    required bool showAsign,
    bool showFlowMovementActor = false,
    bool showFlowDuration = false,
    bool showOtrosMermaResponsible = false,
    required double Function(String key) widthFor,
  }) {
    if (panel.items.isEmpty) return 1;
    final sample = panel.items.length > 40
        ? panel.items.sublist(0, 40)
        : panel.items;
    var maxLines = 1;
    for (final row in sample) {
      final lines = <int>[
        _estimateCellLines(
          _columnValueText(panel, row, 'OPV'),
          widthFor('OPV'),
        ),
        _estimateCellLines(
          _columnValueText(panel, row, 'LABORATORIO'),
          widthFor('LABORATORIO'),
        ),
        _estimateCellLines(
          _columnValueText(panel, row, 'CLIENTE'),
          widthFor('CLIENTE'),
        ),
        _estimateCellLines(
          _columnValueText(panel, row, 'DESCRIPCION'),
          widthFor('DESCRIPCION'),
        ),
        if (_showServiceColumn)
          _estimateCellLines(
            _columnValueText(panel, row, 'SERVICIO'),
            widthFor('SERVICIO'),
          ),
        _estimateCellLines(
          _columnValueText(panel, row, 'FLUJO'),
          widthFor('FLUJO'),
        ),
      ];
      if (showFlowDuration) {
        lines.add(
          _estimateCellLines(
            _columnValueText(panel, row, 'TIEMPO_POR_FLUJO'),
            widthFor('TIEMPO_POR_FLUJO'),
          ),
        );
      }
      if (showFlowMovementActor) {
        lines.add(
          _estimateCellLines(
            _columnValueText(panel, row, 'QUIEN_REALIZO'),
            widthFor('QUIEN_REALIZO'),
          ),
        );
      }
      if (showOtrosMermaResponsible) {
        lines.add(
          _estimateCellLines(
            _columnValueText(panel, row, 'RESPONSABLE_MERMA'),
            widthFor('RESPONSABLE_MERMA'),
          ),
        );
      }
      if (showAsign) {
        lines.add(
          _estimateCellLines(
            _columnValueText(panel, row, 'ASIGNADO'),
            widthFor('ASIGNADO'),
          ),
        );
      }
      final rowLines = lines.fold<int>(
        1,
        (acc, item) => item > acc ? item : acc,
      );
      if (rowLines > maxLines) maxLines = rowLines;
      if (maxLines >= 3) break;
    }
    return maxLines.clamp(1, 3);
  }

  int _estimateCellLines(String text, double width) {
    final clean = text.trim();
    if (clean.isEmpty) return 1;
    final charPx = (_tableFontSize * 0.56) + 1.5;
    final usableWidth = (width - 8).clamp(charPx, 10000.0);
    final charsPerLine = (usableWidth / charPx).floor().clamp(1, 200);
    return (clean.length / charsPerLine).ceil().clamp(1, 3);
  }

  double _rowHeightForContent(int lines) {
    final normalized = lines.clamp(1, 3);
    final lineHeight = _tableFontSize * 1.35;
    final raw = 10 + (lineHeight * normalized);
    final min = _scaledTableHeight(34);
    final max = _scaledTableHeight(86);
    return raw.clamp(min, max).toDouble();
  }

  DataColumn _tableDataColumn(
    String key,
    double width, {
    TextAlign textAlign = TextAlign.left,
  }) {
    final label =
        key == 'FLUJO' &&
            widget.panelMode == OrdenesTrabajoPanelMode.estado &&
            !widget.isReportesTaller
        ? ((ref.read(_filterProvider).estsegu ?? '').trim().isNotEmpty
              ? 'Flujo recorrido'
              : 'Flujo actual')
        : _columnTitles[key] ?? key;
    return DataColumn(
      label: SizedBox(
        width: width,
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
        ),
      ),
    );
  }

  Widget _tableCellText(
    String text, {
    required double width,
    int maxLines = 1,
    TextAlign textAlign = TextAlign.left,
  }) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        softWrap: maxLines > 1,
        textAlign: textAlign,
      ),
    );
  }

  Future<void> _showViewConfigDialog(
    OrdenTrabajoPanelResponse panel,
    bool showAsign,
  ) async {
    final showFlowMovementActor =
        !widget.isReportesTaller &&
        widget.panelMode == OrdenesTrabajoPanelMode.estado &&
        panel.roleCode.trim().toUpperCase() == 'JEF_TALLER';
    final selectedFlow = ref.read(_filterProvider).estsegu?.trim();
    final showFlowDuration =
        showFlowMovementActor &&
        selectedFlow != null &&
        selectedFlow.isNotEmpty;
    final keys = _columnConfigKeys(
      showAsign,
      showFlowMovementActor: showFlowMovementActor,
      showFlowDuration: showFlowDuration,
    );
    var draftFilterFont = _filterFontSize;
    var draftTableFont = _tableFontSize;
    final autoWidths = _computeAutoColumnWidths(
      panel,
      showAsign: showAsign,
      showFlowMovementActor: showFlowMovementActor,
      showFlowDuration: showFlowDuration,
    );
    final draftWidths = <String, double>{
      for (final key in keys) key: _resolvedColumnWidth(key, autoWidths),
    };
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Configurar vista'),
          content: SizedBox(
            width: 720,
            height: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tamaño de fuente',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: draftFilterFont + 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Filtros (${draftFilterFont.toStringAsFixed(1)})',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: draftFilterFont,
                    ),
                  ),
                  Slider(
                    value: draftFilterFont,
                    min: 11,
                    max: 18,
                    divisions: 14,
                    label: draftFilterFont.toStringAsFixed(1),
                    onChanged: (value) {
                      setDialogState(() => draftFilterFont = value);
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Consulta (${draftTableFont.toStringAsFixed(1)})',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: draftFilterFont,
                    ),
                  ),
                  Slider(
                    value: draftTableFont,
                    min: 11,
                    max: 18,
                    divisions: 14,
                    label: draftTableFont.toStringAsFixed(1),
                    onChanged: (value) {
                      setDialogState(() => draftTableFont = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  Text(
                    'Ancho de columnas',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: draftFilterFont + 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final key in keys)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 120,
                            child: Text(
                              _columnTitles[key] ?? key,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: draftFilterFont,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: draftWidths[key]!,
                              min: _columnMinWidth(key),
                              max: _columnMaxWidth(key),
                              divisions: 90,
                              label: draftWidths[key]!.round().toString(),
                              onChanged: (value) {
                                setDialogState(() => draftWidths[key] = value);
                              },
                            ),
                          ),
                          SizedBox(
                            width: 42,
                            child: Text(
                              draftWidths[key]!.round().toString(),
                              style: TextStyle(fontSize: draftFilterFont),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setDialogState(() {
                  draftFilterFont = 13;
                  draftTableFont = 13;
                  for (final key in keys) {
                    draftWidths[key] =
                        autoWidths[key] ?? _defaultColumnWidths[key] ?? 90;
                  }
                });
              },
              child: const Text('Restablecer'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cerrar'),
            ),
            ElevatedButton(
              onPressed: () {
                final fontRatio =
                    draftTableFont / _tableFontSize.clamp(8.0, 60.0);
                setState(() {
                  _filterFontSize = draftFilterFont;
                  _tableFontSize = draftTableFont;
                  _columnWidths.clear();
                  for (final key in keys) {
                    _columnWidths[key] = draftWidths[key]! * fontRatio;
                  }
                  _columnWidthsFontRef = draftTableFont;
                });
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
  }

  OrdenTrabajoItem? _findSelected(List<OrdenTrabajoItem> items) {
    for (final row in items) {
      if (_selectedIords.contains(row.iord)) return row;
    }
    return null;
  }

  void _toggleSelectAll(List<OrdenTrabajoItem> rows) {
    setState(() {
      final allSelected =
          rows.isNotEmpty &&
          rows.every((row) => _selectedIords.contains(row.iord));
      if (allSelected) {
        for (final row in rows) {
          _selectedIords.remove(row.iord);
        }
      } else {
        for (final row in rows) {
          _selectedIords.add(row.iord);
        }
      }
    });
  }

  void _toggleRowSelection(String iord, bool selected) {
    setState(() {
      if (selected) {
        _selectedIords.add(iord);
      } else {
        _selectedIords.remove(iord);
      }
    });
  }

  void _selectSingleInventoryOrd(String iord, bool selected) {
    setState(() {
      _selectedIords.clear();
      if (selected) _selectedIords.add(iord);
    });
  }

  void _syncSelection(List<OrdenTrabajoItem> rows) {
    final visible = rows.map((row) => row.iord).toSet();
    _selectedIords.removeWhere((iord) => !visible.contains(iord));
  }

  static const List<String> _jobDisplayOrder = <String>['OD', 'OI', 'ADD'];

  int _jobSortWeight(String value) {
    final normalized = _normalizeJob(value);
    final index = _jobDisplayOrder.indexOf(normalized);
    return index >= 0 ? index : _jobDisplayOrder.length;
  }

  List<Map<String, String>> _sortEditableDetailRows(
    List<Map<String, String>> rows,
  ) {
    final knownRows = <String, Map<String, String>>{};
    final extraRows = <Map<String, String>>[];

    for (final row in rows) {
      final normalizedJob = _normalizeJob(row['job'] ?? '');
      if (_jobDisplayOrder.contains(normalizedJob) &&
          !knownRows.containsKey(normalizedJob)) {
        knownRows[normalizedJob] = row;
      } else {
        extraRows.add(row);
      }
    }

    final sorted = <Map<String, String>>[
      for (final job in _jobDisplayOrder)
        knownRows[job] ??
            <String, String>{
              'key': 'row-${job.toLowerCase()}',
              'job': job,
              'esf': '',
              'cil': '',
              'eje': '',
            },
    ];

    extraRows.sort((a, b) {
      final byJob = _jobSortWeight(
        a['job'] ?? '',
      ).compareTo(_jobSortWeight(b['job'] ?? ''));
      if (byJob != 0) return byJob;
      return (a['key'] ?? '').compareTo(b['key'] ?? '');
    });
    sorted.addAll(extraRows);
    return sorted;
  }

  List<TallerEtiquetaOrdLegacyDetail> _sortLegacyEtiquetaDetails(
    Iterable<TallerEtiquetaOrdLegacyDetail> details,
  ) {
    final sorted = details.toList(growable: false).toList();
    sorted.sort((a, b) {
      final byJob = _jobSortWeight(
        a.job ?? '',
      ).compareTo(_jobSortWeight(b.job ?? ''));
      if (byJob != 0) return byJob;
      return (a.job ?? '').compareTo(b.job ?? '');
    });
    return sorted;
  }

  String _resolveLaboratorioDescripcion(
    String laborValue,
    List<OrdenTrabajoLaboratorioOption> laboratorios,
  ) {
    final clean = laborValue.trim();
    if (clean.isEmpty) return '-';
    final laborId = _parseLaboratorioId(clean);
    if (laborId == null) return clean;
    for (final item in laboratorios) {
      if (item.id == laborId) {
        final lab = item.lab.trim();
        return lab.isEmpty ? laborId.toString() : lab;
      }
    }
    return laborId.toString();
  }

  List<OrdenTrabajoLaboratorioOption> _filterLaboratoriosByTipo(
    List<OrdenTrabajoLaboratorioOption> laboratorios,
    String? tipo,
    String? suc,
  ) {
    final tipoNorm = (tipo ?? '').trim().toUpperCase();
    final sucNorm = (suc ?? '').trim().toUpperCase();
    final filtered = laboratorios
        .where((item) {
          final matchesTipo =
              tipoNorm.isEmpty || item.tipoLab.trim().toUpperCase() == tipoNorm;
          final itemSuc = item.suc.trim().toUpperCase();
          final matchesSuc =
              sucNorm.isEmpty || itemSuc.isEmpty || itemSuc == sucNorm;
          return matchesTipo && matchesSuc;
        })
        .toList(growable: false);
    return _dedupeLaboratorios(filtered);
  }

  List<OrdenTrabajoLaboratorioOption> _laboratoriosDetallePorTipo(
    List<OrdenTrabajoLaboratorioOption> laboratorios,
    String tipo,
    String suc,
    String selectedLaborValue,
  ) {
    final byTipo = _filterLaboratoriosByTipo(laboratorios, tipo, suc).toList();
    final selectedId = _parseLaboratorioId(selectedLaborValue);
    if (selectedId == null) return byTipo;
    if (byTipo.any((item) => item.id == selectedId)) return byTipo;
    for (final item in laboratorios) {
      if (item.id == selectedId) {
        byTipo.add(item);
        break;
      }
    }
    return _dedupeLaboratorios(byTipo);
  }

  List<OrdenTrabajoLaboratorioOption> _dedupeLaboratorios(
    List<OrdenTrabajoLaboratorioOption> laboratorios,
  ) {
    final seen = <int>{};
    final out = <OrdenTrabajoLaboratorioOption>[];
    for (final item in laboratorios) {
      if (item.id <= 0 || !seen.add(item.id)) continue;
      out.add(item);
    }
    return out;
  }

  int? _parseLaboratorioId(String value) {
    final parsedInt = int.tryParse(value);
    if (parsedInt != null) return parsedInt;
    final parsedDouble = double.tryParse(value);
    if (parsedDouble == null || !parsedDouble.isFinite) return null;
    final truncated = parsedDouble.truncate();
    if ((parsedDouble - truncated).abs() > 0.000001) return null;
    return truncated;
  }

  String? _deferredLoadMessage(OrdenesTrabajoFilter filter) {
    if (!_shouldDeferPanelResults(filter)) return null;
    if (widget.isReportesTaller) {
      if (_isControlCalidadReportUser) {
        return 'Presiona “Aplicar filtros” para consultar las órdenes visibles. Puedes elegir un criterio para acotar los resultados.';
      }
      return 'Selecciona al menos un criterio y presiona “Aplicar filtros” para consultar las órdenes.';
    }
    if (widget.panelMode == OrdenesTrabajoPanelMode.estado) {
      return 'Presiona “Aplicar filtros” para consultar todas las ORDs permitidas. Puedes agregar criterios para acotar el resultado.';
    }
    if (widget.panelMode == OrdenesTrabajoPanelMode.entregadas) {
      return 'El panel de entregadas no carga registros automáticamente. Aplica al menos un filtro para consultar.';
    }
    return null;
  }

  bool _shouldDeferPanelResults(OrdenesTrabajoFilter filter) {
    if (_requiresManualFilterBeforeResults) return filter.deferResults;
    if (widget.panelMode != OrdenesTrabajoPanelMode.entregadas) return false;
    return !_hasManualPanelFilters(filter);
  }

  bool _hasManualPanelFilters(OrdenesTrabajoFilter filter) {
    bool hasText(String? value) => (value ?? '').trim().isNotEmpty;
    return hasText(filter.iord) ||
        hasText(filter.idfol) ||
        hasText(filter.client) ||
        hasText(filter.art) ||
        hasText(filter.tipo) ||
        hasText(filter.labor) ||
        hasText(filter.estatus) ||
        hasText(filter.estsegu) ||
        filter.fecIni != null ||
        filter.fecFin != null ||
        hasText(filter.asign) ||
        hasText(filter.tipom) ||
        hasText(filter.motr) ||
        hasText(filter.search) ||
        filter.otros ||
        (_isAdmin && hasText(filter.suc));
  }

  String _normalizeLaboratorioValue(String value) {
    final clean = value.trim();
    if (clean.isEmpty) return '';
    final laborId = _parseLaboratorioId(clean);
    return laborId?.toString() ?? clean;
  }

  String? _resolveLaboratorioSucursal(
    String laborValue,
    List<OrdenTrabajoLaboratorioOption> laboratorios,
  ) {
    final laborId = _parseLaboratorioId(laborValue.trim());
    if (laborId == null || laborId <= 0) return null;
    for (final item in laboratorios) {
      if (item.id != laborId) continue;
      final suc = (item.labSuc.trim().isNotEmpty ? item.labSuc : item.suc)
          .trim()
          .toUpperCase();
      return suc.isEmpty ? null : suc;
    }
    return null;
  }

  String _resolveColaboradorSucForPanelRows(
    List<OrdenTrabajoItem> rows,
    List<OrdenTrabajoLaboratorioOption> laboratorios,
  ) {
    if (rows.isEmpty) {
      throw StateError(
        'No se identificaron ORDs seleccionadas para asignar colaborador.',
      );
    }
    final sucs = <String>{};
    for (final row in rows) {
      final labor = row.labor.trim();
      if (labor.isEmpty) {
        throw StateError(
          'La ORD ${row.iord} no tiene laboratorio asignado. Asigna laboratorio antes de seleccionar colaborador.',
        );
      }
      final suc = _resolveLaboratorioSucursal(labor, laboratorios);
      if (suc == null) {
        throw StateError(
          'No se pudo determinar la sucursal del laboratorio de la ORD ${row.iord}.',
        );
      }
      sucs.add(suc);
    }
    if (sucs.length != 1) {
      throw StateError(
        'Las ORDs seleccionadas pertenecen a laboratorios de sucursales distintas. Asigna colaborador por sucursal de laboratorio.',
      );
    }
    return sucs.first;
  }

  String? _resolveColaboradorSucForRelacionRows(
    List<OrdenTrabajoEnviarRelacionItem> rows,
    List<OrdenTrabajoLaboratorioOption> laboratorios,
  ) {
    if (rows.isEmpty) return null;
    final sucs = <String>{};
    for (final row in rows) {
      final labor = row.labor.trim();
      if (labor.isEmpty) {
        throw StateError(
          'La ORD ${row.iord} no tiene laboratorio asignado. Asigna laboratorio antes de seleccionar colaborador.',
        );
      }
      final suc = _resolveLaboratorioSucursal(labor, laboratorios);
      if (suc == null) {
        throw StateError(
          'No se pudo determinar la sucursal del laboratorio de la ORD ${row.iord}.',
        );
      }
      sucs.add(suc);
    }
    if (sucs.length != 1) {
      throw StateError(
        'Las ORDs relacionadas pertenecen a laboratorios de sucursales distintas. Captura solo ORDs de la misma sucursal de laboratorio.',
      );
    }
    return sucs.first;
  }

  String _stateErrorText(StateError error) {
    return error.toString().replaceFirst('Bad state: ', '').trim();
  }

  String _flowDescripcion(String estsegu, String estseguDesc) {
    final code = estsegu.trim();
    final desc = estseguDesc.trim();
    if (code.isEmpty && desc.isEmpty) return 'SIN FLUJO';
    if (code.isEmpty) return desc;
    if (desc.isEmpty) return code;
    return '$code $desc';
  }

  bool _isAnuladaFlow(String? value) {
    final normalized = (value ?? '').trim().toUpperCase();
    return normalized == '4' || normalized.startsWith('4 ');
  }

  List<Map<String, String>> _toEditableDetailRows(
    List<Map<String, dynamic>> details,
  ) {
    final rows = <Map<String, String>>[];
    var index = 0;
    for (final item in details) {
      rows.add({
        'key': 'row-$index',
        'iordp': _textOf(item['IORDP']),
        'job': _textOf(item['JOB']),
        'esf': _textOf(item['ESF']),
        'cil': _textOf(item['CIL']),
        'eje': _textOf(item['EJE']),
      });
      index++;
    }
    if (rows.isEmpty) {
      rows.addAll([
        {'key': 'row-od', 'job': 'OD', 'esf': '', 'cil': '', 'eje': ''},
        {'key': 'row-oi', 'job': 'OI', 'esf': '', 'cil': '', 'eje': ''},
        {'key': 'row-add', 'job': 'ADD', 'esf': '', 'cil': '', 'eje': ''},
      ]);
    }
    return _sortEditableDetailRows(rows);
  }

  String _normalizeJob(String value) => value.trim().toUpperCase();

  int? _parseIntLike(String value) {
    final clean = value.trim();
    if (clean.isEmpty) return null;
    final parsedInt = int.tryParse(clean);
    if (parsedInt != null) return parsedInt;
    final parsedDouble = double.tryParse(clean);
    if (parsedDouble == null || !parsedDouble.isFinite) return null;
    final truncated = parsedDouble.truncate();
    if ((parsedDouble - truncated).abs() > 0.000001) return null;
    return truncated;
  }

  bool _isFlowStatus(String value, double expected) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || !parsed.isFinite) return false;
    return (parsed - expected).abs() <= 0.0001;
  }

  String _textOf(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _normalizeBase64Data(String value) {
    final text = value.trim();
    if (text.isEmpty) return '';
    final comma = text.indexOf(',');
    if (text.startsWith('data:') && comma >= 0) {
      return text.substring(comma + 1).trim();
    }
    return text;
  }

  DateTime? _toDate(dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  Widget _filterField(
    TextEditingController ctrl,
    String label, {
    double width = 140,
    bool enabled = true,
  }) {
    final scaledWidth = (width * _filterScale).clamp(width * 0.9, width * 1.7);
    return SizedBox(
      width: scaledWidth.toDouble(),
      child: TextField(
        controller: ctrl,
        enabled: enabled,
        style: TextStyle(fontSize: _filterFontSize),
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          labelText: label,
          labelStyle: TextStyle(fontSize: _filterFontSize),
          floatingLabelStyle: TextStyle(
            fontSize: (_filterFontSize - 0.6).clamp(10.0, 18.0),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: (10 * _filterScale).clamp(8.0, 16.0),
            vertical: (10 * _filterScale).clamp(8.0, 16.0),
          ),
        ),
      ),
    );
  }

  Widget _dropdownField({
    required String label,
    required String? value,
    required double width,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?>? onChanged,
  }) {
    final safeValue = _coerceDropdownValue(value, items);
    final scaledWidth = (width * _filterScale).clamp(width * 0.9, width * 1.7);
    return SizedBox(
      width: scaledWidth.toDouble(),
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label-${safeValue ?? 'ALL'}'),
        initialValue: safeValue,
        isDense: true,
        isExpanded: true,
        items: items,
        onChanged: onChanged,
        style: TextStyle(fontSize: _filterFontSize, color: Colors.black87),
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          labelText: label,
          labelStyle: TextStyle(fontSize: _filterFontSize),
          floatingLabelStyle: TextStyle(
            fontSize: (_filterFontSize - 0.6).clamp(10.0, 18.0),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: (10 * _filterScale).clamp(8.0, 16.0),
            vertical: (10 * _filterScale).clamp(8.0, 16.0),
          ),
        ),
      ),
    );
  }

  String? _coerceDropdownValue(
    String? value,
    List<DropdownMenuItem<String>> items,
  ) {
    if (value == null) return null;
    for (final item in items) {
      if (item.value == value) {
        return value;
      }
    }
    return null;
  }

  bool _showAsignFilter(String roleCodeRaw) {
    final role = roleCodeRaw.trim().toUpperCase();
    if (_isAdmin) return true;
    return role == 'JEF_TALLER' ||
        role == 'TALLER' ||
        role == 'ANALISTA_ORD' ||
        role == 'ANALISTA' ||
        role == 'CONTROL_CALIDAD' ||
        role == 'ENC_MAQUILA' ||
        role == 'ENCARGADO_MAQUILA' ||
        role == 'ENC_BISEL' ||
        role == 'ENCARGADO_BISELADO';
  }

  bool _canEditOrdDetail(String roleCodeRaw) {
    final role = roleCodeRaw.trim().toUpperCase();
    if (_isAdmin) return true;
    return role == 'JEF_TALLER' ||
        role == 'TALLER' ||
        role == 'ANALISTA_ORD' ||
        role == 'ANALISTA';
  }

  bool _canManageOrdTipoAndPrint(String roleCodeRaw) {
    final role = roleCodeRaw.trim().toUpperCase();
    if (_isAdmin) return true;
    return role == 'JEF_TALLER' || role == 'ANALISTA_ORD' || role == 'ANALISTA';
  }

  bool _isCambioMermaAuthorizationRole(String roleCodeRaw) {
    final role = roleCodeRaw.trim().toUpperCase();
    return role == 'ANALISTA_INV' || role == 'INVJEF' || role == 'SUPDEINV';
  }

  Widget _dateChip({
    required String label,
    required DateTime? value,
    required VoidCallback onPick,
    VoidCallback? onClear,
  }) {
    final iconSize = (_filterFontSize + 2).clamp(14.0, 20.0);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: (8 * _filterScale).clamp(6.0, 14.0),
        vertical: (4 * _filterScale).clamp(3.0, 10.0),
      ),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ${_fmtDate(value)}',
            style: TextStyle(fontSize: _filterFontSize),
          ),
          const SizedBox(width: 4),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Seleccionar fecha',
            onPressed: onPick,
            icon: Icon(Icons.calendar_today, size: iconSize),
          ),
          if (onClear != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Limpiar fecha',
              onPressed: onClear,
              icon: Icon(Icons.clear, size: iconSize),
            ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required bool enabled,
    required VoidCallback? onPressed,
  }) {
    final iconSize = (_filterFontSize + 2).clamp(14.0, 20.0);
    return ElevatedButton.icon(
      onPressed: enabled ? onPressed : null,
      style: ElevatedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.symmetric(
          horizontal: (12 * _filterScale).clamp(8.0, 20.0),
          vertical: (8 * _filterScale).clamp(6.0, 14.0),
        ),
        textStyle: TextStyle(
          fontSize: _filterFontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      icon: Icon(icon, size: iconSize),
      label: Text(label),
    );
  }

  Future<void> _pickDate({
    required DateTime? initial,
    required void Function(DateTime value) onChange,
  }) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    onChange(picked);
  }

  Future<void> _reload() async {
    ref.invalidate(_panelProvider);
    await ref.read(_panelProvider.future);
    if (!mounted) return;
    setState(() {
      // Mantener selección solamente del resultado visible tras recarga.
      _syncSelection(
        ref.read(_panelProvider).valueOrNull?.items ??
            const <OrdenTrabajoItem>[],
      );
    });
  }

  Future<void> _exportExcel() async {
    if (_exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      final filter = ref.read(_filterProvider);
      final bytes = await ref
          .read(ordenesTrabajoApiProvider)
          .exportExcel(filter);
      final date = _fmtDate(DateTime.now());
      final saved = await getExcelExporter().save(
        bytes,
        'ordenes_trabajo_$date.xlsx',
      );
      if (!mounted) return;
      _showError(
        saved
            ? 'Excel descargado con todos los resultados de los filtros.'
            : 'Descarga cancelada.',
      );
    } catch (error) {
      if (mounted) _showError('No se pudo descargar el Excel: $error');
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  void _applyFilters({required bool showAsign, required bool showOtros}) {
    final current = ref.read(_filterProvider);
    final appliedFilter = current.copyWith(
      iord: _iordCtrl.text,
      idfol: _idfolCtrl.text,
      client: _clientCtrl.text,
      art: null,
      tipo: _tipoValue,
      labor: _laboratorioId,
      estatus: null,
      estsegu: _estseguValue,
      otros: showOtros && _otrosValue,
      fecIni: _fecIni,
      fecFin: _fecFin,
      asign: showAsign ? _asignValue : null,
      tipom: null,
      motr: null,
      suc: _selectedFilterSuc,
      search: null,
      deferResults: false,
      page: 1,
      pageSize: _usesEstadoPageSize ? 20 : current.pageSize,
    );
    if (widget.isReportesTaller &&
        !_isControlCalidadReportUser &&
        !_hasManualPanelFilters(appliedFilter)) {
      ref.read(_filterProvider.notifier).state = appliedFilter.copyWith(
        deferResults: true,
      );
      setState(() => _selectedIords.clear());
      _showError('Selecciona al menos un criterio para consultar.');
      return;
    }
    ref.read(_filterProvider.notifier).state = appliedFilter;
    setState(() => _selectedIords.clear());
  }

  void _clearFilters() {
    _iordCtrl.clear();
    _idfolCtrl.clear();
    _clientCtrl.clear();
    _sucCtrl.clear();
    setState(() {
      _asignValue = null;
      _tipoValue = null;
      _laboratorioId = null;
      _estseguValue = null;
      _otrosValue = false;
      _fecIni = null;
      _fecFin = null;
      _selectedIords.clear();
    });

    ref.read(_filterProvider.notifier).state = OrdenesTrabajoFilter(
      suc: null,
      panelMode: widget.panelMode,
      reportMode: widget.isReportesTaller,
      deferResults: _requiresManualFilterBeforeResults,
      pageSize: _usesEstadoPageSize ? 20 : 25,
    );
  }

  String? get _selectedFilterSuc {
    final suc = _sucCtrl.text.trim().toUpperCase();
    return suc.isEmpty ? null : suc;
  }

  String? get _selectedSucursalFilterValue {
    return _selectedFilterSuc;
  }

  String _resolveColaboradorSuc({String? preferredSuc}) {
    final candidates = <String?>[preferredSuc, _selectedFilterSuc, _userSuc];
    for (final candidate in candidates) {
      final normalized = (candidate ?? '').trim().toUpperCase();
      if (normalized.isNotEmpty) return normalized;
    }
    return '';
  }

  List<DropdownMenuItem<String>> _buildSucursalFilterItems(
    OrdenTrabajoPanelResponse panel,
  ) {
    final options = _visibleSucursalOptions(panel);
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem<String>(value: null, child: Text('Todos')),
    ];
    items.addAll(
      options.map(
        (item) => DropdownMenuItem<String>(
          value: item.suc.trim().toUpperCase(),
          child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
    return items;
  }

  List<DropdownMenuItem<String>> _buildAsignadoFilterItems() {
    final selectedValue = (_asignValue ?? '').trim();
    final options = [..._asignadoOptions];
    if (selectedValue.isNotEmpty &&
        !options.any((item) => item.idopv.trim() == selectedValue)) {
      options.add(
        OrdenTrabajoColaboradorOption(
          idopv: selectedValue,
          label: selectedValue,
          nomb: '',
          apelp: '',
          apelm: '',
          suc: _selectedFilterSuc ?? '',
        ),
      );
    }
    return <DropdownMenuItem<String>>[
      const DropdownMenuItem<String>(value: null, child: Text('Todos')),
      ...options.map(
        (item) => DropdownMenuItem<String>(
          value: item.idopv.trim(),
          child: Text(
            item.label.trim().isEmpty ? item.idopv : item.label.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];
  }

  List<OrdenTrabajoSucursalOption> _visibleSucursalOptions(
    OrdenTrabajoPanelResponse panel,
  ) {
    final currentSuc = (_selectedFilterSuc ?? '').trim().toUpperCase();
    final allowedSucs = panel.allowedSucs
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet();
    final filtered = _isAdmin || allowedSucs.isEmpty
        ? _sucursalOptions
        : _sucursalOptions
              .where(
                (item) => allowedSucs.contains(item.suc.trim().toUpperCase()),
              )
              .toList(growable: false);
    if (filtered.isNotEmpty) return filtered;
    if (currentSuc.isEmpty) return const <OrdenTrabajoSucursalOption>[];
    return <OrdenTrabajoSucursalOption>[
      OrdenTrabajoSucursalOption(suc: currentSuc, label: currentSuc, desc: ''),
    ];
  }

  void _scheduleFilterCatalogSync(String? roleCodeRaw) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_sucursalOptions.isEmpty && !_loadingSucursalOptions) {
        unawaited(_loadSucursalOptions());
      }
      final normalizedRole = (roleCodeRaw ?? '').trim();
      if (normalizedRole.isEmpty) return;
      final canShowAsign = _showAsignFilter(normalizedRole);
      if (canShowAsign) {
        unawaited(_loadAsignadoOptionsForCurrentSuc());
      } else if (_asignadoOptions.isNotEmpty || _asignValue != null) {
        setState(() {
          _asignadoOptions = const <OrdenTrabajoColaboradorOption>[];
          _asignValue = null;
          _lastAsignadosSuc = null;
        });
      }
    });
  }

  Future<void> _loadSucursalOptions() async {
    if (_loadingSucursalOptions) return;
    _loadingSucursalOptions = true;
    try {
      final items = [
        ...await ref.read(ordenesTrabajoApiProvider).fetchSucursales(),
      ];
      if (!mounted) return;
      items.sort(
        (a, b) =>
            a.suc.trim().toUpperCase().compareTo(b.suc.trim().toUpperCase()),
      );
      setState(() {
        _sucursalOptions = items;
      });
    } catch (e) {
      if (!mounted) return;
      _showError(
        apiErrorMessage(e, fallback: 'No se pudieron cargar las sucursales.'),
      );
    } finally {
      _loadingSucursalOptions = false;
    }
  }

  Future<void> _loadAsignadoOptionsForCurrentSuc({bool force = false}) async {
    final suc = (_selectedFilterSuc ?? _userSuc).trim().toUpperCase();
    if (suc.isEmpty) {
      if (_asignadoOptions.isNotEmpty ||
          _asignValue != null ||
          _lastAsignadosSuc != null) {
        setState(() {
          _asignadoOptions = const <OrdenTrabajoColaboradorOption>[];
          _asignValue = null;
          _lastAsignadosSuc = null;
        });
      }
      return;
    }
    if (!force && !_loadingAsignadoOptions && _lastAsignadosSuc == suc) {
      return;
    }
    if (_loadingAsignadoOptions) return;

    _loadingAsignadoOptions = true;
    try {
      final items = await ref
          .read(ordenesTrabajoApiProvider)
          .fetchAsignarColaboradores(suc);
      if (!mounted) return;
      setState(() {
        _asignadoOptions = items;
        _lastAsignadosSuc = suc;
        if (_asignValue != null &&
            !_asignadoOptions.any(
              (item) => item.idopv.trim() == _asignValue!.trim(),
            )) {
          _asignValue = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      _showError(
        apiErrorMessage(e, fallback: 'No se pudieron cargar los asignados.'),
      );
    } finally {
      _loadingAsignadoOptions = false;
    }
  }

  void _changePage(int page) {
    final current = ref.read(_filterProvider);
    ref.read(_filterProvider.notifier).state = current.copyWith(
      page: page,
      pageSize: _usesEstadoPageSize ? 20 : current.pageSize,
    );
    setState(() => _selectedIords.clear());
  }

  Future<void> _showDetail(
    String iord,
    OrdenTrabajoPanelResponse? panel,
  ) async {
    try {
      final detail = await ref
          .read(ordenesTrabajoApiProvider)
          .fetchDetail(iord);
      if (!mounted) return;
      final header = detail.header;
      final laboratorios =
          panel?.laboratorios ?? const <OrdenTrabajoLaboratorioOption>[];
      final jobRows = _toEditableDetailRows(detail.details);
      final ordId = _textOf(header['IORD'], fallback: iord);
      final idfol = _textOf(header['IDFOL']);
      final cliente = _textOf(header['CLIEN']);
      final razonSocial = _textOf(
        header['RAZONSOCIALRECEPTOR'],
        fallback: _textOf(header['NCLIENTE']),
      );
      final createdAt = _fmtDate(_toDate(header['FCNS']));
      final fEntrega = _fmtDate(_toDate(header['FCNM']));
      var hrEnt = _formatHourMinuteValue(
        header['HR_ENT'],
        fallback: _formatHourMinuteValue(header['HREN']),
      );
      final articulo = _textOf(header['ART']);
      final descArticulo = _textOf(
        header['DESCART'],
        fallback: _textOf(header['DESCRT']),
      );
      final piezas = _textOf(header['CTD']);
      final flujoCode = _textOf(header['ESTSEGU']);
      final flujoDesc = _textOf(header['ESTSEGU_DESC']);
      final flujo = '$flujoCode $flujoDesc'.trim();
      final tipoOrd = _textOf(header['TIPO']);
      var selectedTipo = tipoOrd.trim().toUpperCase();
      if (selectedTipo != 'TALLADO' && selectedTipo != 'BISELADO') {
        selectedTipo = tipoOrd.trim();
      }
      final sucOrd = _textOf(header['SUC']);
      final tipom = _parseIntLike(
        _textOf(header['TIPOM'], fallback: _textOf(header['TPOM'])),
      );
      var selectedLab = _normalizeLaboratorioValue(_textOf(header['LABOR']));
      var comentarios = _textOf(header['COMAD']);
      final availableJobs = <String>{'OD', 'OI', 'ADD'};
      const detailGridFontSize = 18.0;
      const detailGridHeaderFontSize = 18.0;
      final isGarantiaPanel =
          widget.panelMode == OrdenesTrabajoPanelMode.entregadas;
      final allowedActions = panel?.allowedActions ?? const <String>{};
      bool can(String action) => _isAdmin || allowedActions.contains(action);
      final canGarantiaPanelDetail = can('GARANTIA');
      final canEditDetail = isGarantiaPanel
          ? canGarantiaPanelDetail
          : (_isAdmin || _canEditOrdDetail(panel?.roleCode ?? ''));
      final canManageTipoAndPrint = _canManageOrdTipoAndPrint(
        panel?.roleCode ?? '',
      );
      final isEstadoPanel = widget.panelMode == OrdenesTrabajoPanelMode.estado;
      final isConsultaDetalle =
          isEstadoPanel ||
          widget.panelMode == OrdenesTrabajoPanelMode.anulados ||
          !canEditDetail;
      final isRegresoFlow =
          _isFlowStatus(flujoCode, 9.1) || _isFlowStatus(flujoCode, 9.2);
      final isSinFlujo = flujoCode.trim().isEmpty;
      final isFlowGarantiaPendiente = _isFlowStatus(flujoCode, 9.3);
      final showGarantiaBtn =
          isGarantiaPanel &&
          canGarantiaPanelDetail &&
          _isFlowStatus(flujoCode, 11);
      final showCambioMaterialBtn =
          ((tipom == 1 && (isRegresoFlow || isEstadoPanel)) ||
              (isSinFlujo && !isEstadoPanel)) &&
          (can('CAMBIO_MATERIAL') || isEstadoPanel);
      final showMermaBtn =
          tipom == 2 && ((isRegresoFlow && can('MERMA')) || isEstadoPanel);
      final showAplicarMermaCambioBtn =
          !isEstadoPanel &&
          isFlowGarantiaPendiente &&
          (can('CAMBIO_MATERIAL') || can('MERMA'));
      final firmaClienteBase64 = _normalizeBase64Data(detail.firmaCliente);
      final showEntregaEvidenceBtn =
          isEstadoPanel &&
          _isFlowStatus(flujoCode, 11) &&
          firmaClienteBase64.isNotEmpty;

      Future<bool> saveCurrentDetail({required bool showSuccessMessage}) async {
        try {
          final hrEntValue = hrEnt.trim();
          if (hrEntValue.isNotEmpty && !_isValidHourMinute(hrEntValue)) {
            _showError('HR_ENT debe capturarse en formato HH:MM.');
            return false;
          }
          final laborId = _parseLaboratorioId(selectedLab);
          await ref
              .read(ordenesTrabajoApiProvider)
              .saveDetail(
                ordId,
                labor: laborId,
                tipo: canManageTipoAndPrint ? selectedTipo : null,
                hrEnt: hrEntValue.isEmpty ? null : hrEntValue,
                comentarios: comentarios,
                suc: _resolveRequestedSucForOps(sucOrd),
                details: jobRows,
              );
          if (!mounted) return false;
          if (showSuccessMessage) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Cambios de ORD guardados.')),
            );
          }
          await _reload();
          return true;
        } catch (e) {
          if (!mounted) return false;
          _showError(
            apiErrorMessage(e, fallback: 'No se pudo guardar detalle ORD'),
          );
          return false;
        }
      }

      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final laboratoriosByTipo = _laboratoriosDetallePorTipo(
              laboratorios,
              selectedTipo,
              sucOrd,
              selectedLab,
            );
            final editableLaboratorios = laboratoriosByTipo.isNotEmpty
                ? laboratoriosByTipo
                : laboratorios;
            final selectedLabDropdownValue =
                editableLaboratorios.any(
                  (lab) => lab.id.toString() == selectedLab,
                )
                ? selectedLab
                : null;
            final laboratorioLabel = () {
              if (selectedLab.isEmpty) return '';
              final selectedLabId = _parseLaboratorioId(selectedLab);
              final options = editableLaboratorios;
              if (selectedLabId != null) {
                for (final lab in options) {
                  if (lab.id == selectedLabId) {
                    return lab.lab.trim().isEmpty
                        ? lab.id.toString()
                        : lab.lab.trim();
                  }
                }
                for (final lab in laboratorios) {
                  if (lab.id == selectedLabId) {
                    return lab.lab.trim().isEmpty
                        ? lab.id.toString()
                        : lab.lab.trim();
                  }
                }
                return selectedLabId.toString();
              }
              return selectedLab;
            }();
            final selectedTipoDropdownValue =
                selectedTipo == 'TALLADO' || selectedTipo == 'BISELADO'
                ? selectedTipo
                : null;

            return AlertDialog(
              title: const Text('DETALLE DE ORDEN DE TRABAJO'),
              content: SizedBox(
                width: 980,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'ID ORD: $ordId',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            'Fch creación: $createdAt',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          if (canManageTipoAndPrint)
                            SizedBox(
                              width: 180,
                              child: isConsultaDetalle
                                  ? TextFormField(
                                      initialValue: selectedTipo,
                                      readOnly: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Tipo',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    )
                                  : DropdownButtonFormField<String>(
                                      key: ValueKey(
                                        'detalle-tipo-${ordId.trim()}-$selectedTipo',
                                      ),
                                      initialValue: selectedTipoDropdownValue,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Tipo',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      items: const [
                                        DropdownMenuItem<String>(
                                          value: 'TALLADO',
                                          child: Text('TALLADO'),
                                        ),
                                        DropdownMenuItem<String>(
                                          value: 'BISELADO',
                                          child: Text('BISELADO'),
                                        ),
                                      ],
                                      onChanged: (value) {
                                        setDialogState(() {
                                          final nextTipo =
                                              (value ?? selectedTipo).trim();
                                          if (nextTipo == selectedTipo) return;
                                          selectedTipo = nextTipo;
                                          // Al cambiar tipo, el laboratorio se
                                          // reinicia para forzar selección
                                          // compatible con el nuevo tipo.
                                          selectedLab = '';
                                        });
                                      },
                                    ),
                            ),
                          SizedBox(
                            width: 320,
                            child:
                                canEditDetail && editableLaboratorios.isNotEmpty
                                ? DropdownButtonFormField<String>(
                                    key: ValueKey(
                                      'detalle-labor-${ordId.trim()}-$selectedTipo-$selectedLab',
                                    ),
                                    initialValue: selectedLabDropdownValue,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Laboratorio',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    items: editableLaboratorios
                                        .map(
                                          (lab) => DropdownMenuItem<String>(
                                            value: lab.id.toString(),
                                            child: Text(
                                              lab.lab.trim().isEmpty
                                                  ? lab.id.toString()
                                                  : lab.lab.trim(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(growable: false),
                                    onChanged: (value) {
                                      setDialogState(() {
                                        selectedLab = value ?? '';
                                      });
                                    },
                                  )
                                : TextFormField(
                                    initialValue: laboratorioLabel,
                                    readOnly: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Laboratorio',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                          ),
                          SizedBox(
                            width: 220,
                            child: TextFormField(
                              initialValue: idfol,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'IDFOL',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 180,
                            child: TextFormField(
                              initialValue: cliente,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Cliente',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 360,
                            child: TextFormField(
                              initialValue: razonSocial,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Razon social receptor',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 210,
                            child: TextFormField(
                              initialValue: articulo,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Articulo',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            child: TextFormField(
                              initialValue: piezas,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Piezas',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: TextFormField(
                              initialValue: flujo,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Estado flujo',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 360,
                            child: TextFormField(
                              initialValue: descArticulo,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Descripción artículo',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 200,
                            child: TextFormField(
                              initialValue: fEntrega,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Fecha entrega',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            child: TextFormField(
                              initialValue: hrEnt,
                              readOnly: isConsultaDetalle,
                              keyboardType: TextInputType.datetime,
                              inputFormatters: isConsultaDetalle
                                  ? const <TextInputFormatter>[]
                                  : <TextInputFormatter>[
                                      _HourMinuteTextInputFormatter(),
                                      LengthLimitingTextInputFormatter(5),
                                    ],
                              decoration: const InputDecoration(
                                labelText: 'HR_ENT',
                                hintText: 'HH:MM',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: isConsultaDetalle
                                  ? null
                                  : (value) => hrEnt = value,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        key: ValueKey(
                          'detalle-comentarios-${comentarios.length}',
                        ),
                        initialValue: comentarios,
                        minLines: 2,
                        maxLines: 3,
                        readOnly: isConsultaDetalle,
                        decoration: const InputDecoration(
                          labelText: 'Comentarios',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: isConsultaDetalle
                            ? null
                            : (value) => comentarios = value,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Detalle de graduación',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: detailGridHeaderFontSize,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Table(
                        border: TableBorder.all(color: Colors.grey.shade400),
                        columnWidths: const {
                          0: FixedColumnWidth(90),
                          1: FixedColumnWidth(90),
                          2: FixedColumnWidth(90),
                          3: FixedColumnWidth(90),
                        },
                        children: [
                          const TableRow(
                            decoration: BoxDecoration(color: Color(0xFFE9EEF6)),
                            children: [
                              Padding(
                                padding: EdgeInsets.all(6),
                                child: Text(
                                  'JOB',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: detailGridHeaderFontSize,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.all(6),
                                child: Text(
                                  'ESF',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: detailGridHeaderFontSize,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.all(6),
                                child: Text(
                                  'CIL',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: detailGridHeaderFontSize,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.all(6),
                                child: Text(
                                  'EJE',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: detailGridHeaderFontSize,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                          ...jobRows.map(
                            (line) => TableRow(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Focus(
                                    canRequestFocus: false,
                                    skipTraversal: true,
                                    descendantsAreFocusable: false,
                                    child: IgnorePointer(
                                      child: TextFormField(
                                        key: ValueKey(
                                          'job-${line['key']}-${line['job']}',
                                        ),
                                        initialValue: line['job'],
                                        textAlign: TextAlign.center,
                                        readOnly: true,
                                        style: const TextStyle(
                                          fontSize: detailGridFontSize,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: TextFormField(
                                    key: ValueKey(
                                      'esf-${line['key']}-${line['esf']}',
                                    ),
                                    initialValue: line['esf'],
                                    textAlign: TextAlign.center,
                                    readOnly: !canEditDetail,
                                    style: const TextStyle(
                                      fontSize: detailGridFontSize,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    onChanged: canEditDetail
                                        ? (value) => line['esf'] = value
                                        : null,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: TextFormField(
                                    key: ValueKey(
                                      'cil-${line['key']}-${line['cil']}',
                                    ),
                                    initialValue: line['cil'],
                                    textAlign: TextAlign.center,
                                    readOnly: !canEditDetail,
                                    style: const TextStyle(
                                      fontSize: detailGridFontSize,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    onChanged: canEditDetail
                                        ? (value) => line['cil'] = value
                                        : null,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: TextFormField(
                                    key: ValueKey(
                                      'eje-${line['key']}-${line['eje']}',
                                    ),
                                    initialValue: line['eje'],
                                    textAlign: TextAlign.center,
                                    readOnly: !canEditDetail,
                                    style: const TextStyle(
                                      fontSize: detailGridFontSize,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textInputAction: TextInputAction.done,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    onChanged: canEditDetail
                                        ? (value) => line['eje'] = value
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (jobRows
                              .where(
                                (line) => availableJobs.contains(
                                  _normalizeJob(line['job'] ?? ''),
                                ),
                              )
                              .isEmpty)
                            const TableRow(
                              children: [
                                Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text('OD'),
                                ),
                                Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text(''),
                                ),
                                Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text(''),
                                ),
                                Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text(''),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (showGarantiaBtn)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final confirm = await _confirmCambioEstatus(
                        title: 'Confirmar garantia',
                        targetStatus: '9.3 (GARANTIA APLICADA)',
                        total: 1,
                        extraMessage:
                            'Se cambiará la ORD $ordId a estado 9.3 (GARANTIA APLICADA). ¿Deseas continuar?',
                      );
                      if (confirm != true) return;
                      final saved =
                          isConsultaDetalle ||
                          await saveCurrentDetail(showSuccessMessage: false);
                      if (!saved || !mounted || !ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      await _doGarantia(
                        ordId,
                        motivo: comentarios,
                        validateCurrentFlow: false,
                        confirmRequired: false,
                      );
                    },
                    icon: const Icon(Icons.assignment_turned_in),
                    label: const Text('Garantia'),
                  ),
                if (showCambioMaterialBtn)
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _doCambioMaterial(ordId);
                    },
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Cambio material'),
                  ),
                if (showMermaBtn)
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _doMerma(ordId);
                    },
                    icon: const Icon(Icons.warning_amber),
                    label: const Text('Merma'),
                  ),
                if (showAplicarMermaCambioBtn)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final saved =
                          isConsultaDetalle ||
                          await saveCurrentDetail(showSuccessMessage: false);
                      if (!saved || !mounted || !ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      await _showAplicarMermaCambioDialog(ordId);
                    },
                    icon: const Icon(Icons.rule_folder_outlined),
                    label: const Text('Aplicar merma o cambio'),
                  ),
                if (showEntregaEvidenceBtn)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final canPrint =
                          isConsultaDetalle ||
                          await saveCurrentDetail(showSuccessMessage: false);
                      if (!canPrint || !mounted || !ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      await _printEntregaEvidenciaPdf(detail);
                    },
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Imprimir evidencia'),
                  ),
                if (canManageTipoAndPrint && !isGarantiaPanel && !isEstadoPanel)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final canPrint =
                          isConsultaDetalle ||
                          await saveCurrentDetail(showSuccessMessage: false);
                      if (!canPrint || !mounted || !ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      await _printEtiquetasPorIords([ordId], panel: panel);
                    },
                    icon: const Icon(Icons.print),
                    label: const Text('Imprimir etiqueta'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cerrar'),
                ),
                if (!isConsultaDetalle)
                  ElevatedButton(
                    onPressed: () async {
                      final saved = await saveCurrentDetail(
                        showSuccessMessage: true,
                      );
                      if (!saved || !mounted || !ctx.mounted) return;
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('Guardar cambios'),
                  ),
              ],
            );
          },
        ),
      );
    } catch (e) {
      _showError(apiErrorMessage(e, fallback: 'No se pudo cargar detalle ORD'));
    }
  }

  Future<void> _doAutorizarSeleccion() async {
    final iords = _selectedIords.toList(growable: false);
    if (iords.isEmpty) return;
    final api = ref.read(ordenesTrabajoApiProvider);
    var success = 0;
    final errors = <String>[];
    for (final iord in iords) {
      try {
        await api.autorizar(iord);
        success++;
      } catch (e) {
        errors.add('$iord: ${apiErrorMessage(e, fallback: 'Error')}');
      }
    }
    if (!mounted) return;
    if (success > 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('ORDs autorizadas: $success')));
    }
    if (errors.isNotEmpty) {
      _showError(
        'No se autorizaron ${errors.length} ORDs. Revisa permisos/estado.',
      );
    }
    await _reload();
  }

  Future<void> _doAnularSeleccion() async {
    final iords = _selectedIords.toList(growable: false);
    if (iords.isEmpty) {
      _showError('Selecciona una o más ORDs para anular.');
      return;
    }
    String? motivo;
    final panel = ref.read(_panelProvider).valueOrNull;
    if (!widget.isReportesTaller &&
        _requiresAnulacionMotivo(panel?.roleCode ?? '')) {
      motivo = await _captureAnulacionMotivo(iords.length);
      if (motivo == null) return;
    }
    final confirm = await _confirmAnular(iords.length, motivo: motivo);
    if (confirm != true) return;

    await _executeAction(
      () =>
          ref.read(ordenesTrabajoApiProvider).anularLote(iords, motivo: motivo),
    );
  }

  bool _requiresAnulacionMotivo(String roleCodeRaw) {
    const roles = <String>{
      'JEF_TALLER',
      'AUX_JEF_TALLER',
      'AUX_JEFE_TALLER',
      'AUXILIAR_JEF_TALLER',
      'AUXILIAR_JEFE_TALLER',
    };
    return roles.contains(roleCodeRaw.trim().toUpperCase());
  }

  Future<String?> _captureAnulacionMotivo(int total) async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Motivo de anulación'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 500,
            maxLines: 4,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              labelText: 'Motivo',
              hintText: 'Escribe el motivo de la anulación',
              helperText: 'Se aplicará a $total ORD${total == 1 ? '' : 's'}.',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.length < 3) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Captura un motivo de al menos 3 caracteres.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.of(ctx).pop(value);
              },
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _printEtiquetasSeleccion(OrdenTrabajoPanelResponse panel) async {
    final selectedIords = panel.items
        .where((row) => _selectedIords.contains(row.iord))
        .map((row) => row.iord)
        .toList(growable: false);
    if (selectedIords.isEmpty) {
      _showError('Selecciona al menos una ORD para imprimir etiquetas.');
      return;
    }
    await _printEtiquetasPorIords(selectedIords, panel: panel);
  }

  Future<void> _printEtiquetasPorIords(
    List<String> iords, {
    OrdenTrabajoPanelResponse? panel,
  }) async {
    final confirm = await _confirmImprimirEtiquetas(iords.length);
    if (confirm != true) return;

    final selectedRowsByIord = <String, OrdenTrabajoItem>{
      for (final row in panel?.items ?? const <OrdenTrabajoItem>[])
        row.iord: row,
    };
    final api = ref.read(ordenesTrabajoApiProvider);
    final ords = <TallerEtiquetaOrdLegacy>[];
    for (final iord in iords) {
      final row = selectedRowsByIord[iord];
      try {
        final detail = await api.fetchDetail(iord);
        final header = detail.header;
        final details = _sortLegacyEtiquetaDetails(
          detail.details.map(
            (item) => TallerEtiquetaOrdLegacyDetail(
              job: _textOf(item['JOB']),
              esf: _textOf(item['ESF']),
              cil: _textOf(item['CIL']),
              eje: _textOf(item['EJE']),
            ),
          ),
        );
        ords.add(
          TallerEtiquetaOrdLegacy(
            ord: iord,
            description: row?.descArt ?? _textOf(header['DESCART']),
            tipo: row?.tipo ?? _textOf(header['TIPO']),
            clientNumber: _textOf(header['CLIEN']),
            clientName: _textOf(
              header['RAZONSOCIALRECEPTOR'],
              fallback: _textOf(header['NCLIENTE']),
            ),
            fcns: _fmtDate(_toDate(header['FCNS'])),
            deliveryDate: _textOf(
              header['FCNTE'],
              fallback: _textOf(
                header['FCNEN'],
                fallback: _fmtDate(_toDate(header['FCNM'])),
              ),
            ),
            deliveryTime: _textOf(
              header['HR_ENT'],
              fallback: _textOf(header['HREN'], fallback: '-'),
            ),
            comment: _textOf(header['COMAD']),
            details: details,
          ),
        );
      } catch (_) {
        ords.add(
          TallerEtiquetaOrdLegacy(
            ord: iord,
            description: row?.descArt,
            tipo: row?.tipo,
          ),
        );
      }
    }

    if (ords.isEmpty) {
      _showError('No se pudo construir etiquetas para las ORDs seleccionadas.');
      return;
    }

    final doc = _buildEtiquetasLegacyPdf(ords);
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    await Printing.layoutPdf(
      name: 'etiquetas_ords_$y$m$d-$hh$mm.pdf',
      onLayout: (_) => doc.save(),
    );
  }

  Future<bool?> _confirmImprimirEtiquetas(int total) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Imprimir etiquetas'),
        content: Text(
          'Se generará${total == 1 ? '' : 'n'} etiqueta${total == 1 ? '' : 's'} para $total ORD${total == 1 ? '' : 's'}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.print),
            label: const Text('Imprimir etiqueta'),
          ),
        ],
      ),
    );
  }

  pw.Document _buildEtiquetasLegacyPdf(List<TallerEtiquetaOrdLegacy> ords) {
    final doc = pw.Document();
    final pageFormat = PdfPageFormat(
      _legacyEtiquetaWidthMm * PdfPageFormat.mm,
      _legacyEtiquetaHeightMm * PdfPageFormat.mm,
      marginAll: 0,
    );
    for (final ord in ords) {
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(0.8 * PdfPageFormat.mm),
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
              ...buildTicketOrdsLegacySection(
                ords: [ord],
                widthMm: _legacyEtiquetaWidthMm,
                baseFontSize: 6.6,
                smallFontSize: 4.8,
                showSectionTitle: false,
              ),
            ],
          ),
        ),
      );
    }
    return doc;
  }

  Future<void> _printEntregaEvidenciaPdf(
    OrdenTrabajoDetalleResponse detail,
  ) async {
    final firmaBase64 = _normalizeBase64Data(detail.firmaCliente);
    if (firmaBase64.isEmpty) {
      _showError('La ORD no tiene firma de entrega registrada.');
      return;
    }

    final doc = _buildEntregaEvidenciaPdf(
      detail,
      firmaClienteBase64: firmaBase64,
    );
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ordId = _textOf(detail.header['IORD'], fallback: 'ORD');
    await Printing.layoutPdf(
      name: 'evidencia_entrega_${ordId}_$y$m$d-$hh$mm.pdf',
      onLayout: (_) => doc.save(),
    );
  }

  pw.Document _buildEntregaEvidenciaPdf(
    OrdenTrabajoDetalleResponse detail, {
    required String firmaClienteBase64,
  }) {
    final header = detail.header;
    final firmaBytes = base64Decode(base64.normalize(firmaClienteBase64));
    final firmaImage = pw.MemoryImage(firmaBytes);
    final detalleRows = _toEditableDetailRows(detail.details);
    final ordId = _textOf(header['IORD']);
    final idfol = _textOf(header['IDFOL']);
    final folioEntrega = detail.folioEntrega;
    final cliente = _textOf(header['CLIEN']);
    final receptor = _textOf(
      header['RAZONSOCIALRECEPTOR'],
      fallback: _textOf(header['NCLIENTE']),
    );
    final createdAt = _fmtDate(_toDate(header['FCNS']));
    final fechaEntrega = _fmtDate(_toDate(header['FCNM']));
    final hrEnt = _formatHourMinuteValue(
      header['HR_ENT'],
      fallback: _formatHourMinuteValue(header['HREN'], fallback: '-'),
    );
    final articulo = _textOf(header['ART']);
    final descripcion = _textOf(
      header['DESCART'],
      fallback: _textOf(header['DESCRT']),
    );
    final piezas = _textOf(header['CTD']);
    final flujo = _flowDescripcion(
      _textOf(header['ESTSEGU']),
      _textOf(header['ESTSEGU_DESC']),
    );
    final tipo = _textOf(header['TIPO']);
    final laboratorio = _textOf(header['LABOR']);
    final comentarios = _textOf(header['COMAD']);

    pw.Widget field(String label, String value, {double? width}) {
      final content = value.trim().isEmpty ? 'N/D' : value.trim();
      return pw.Container(
        width: width,
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              content,
              style: const pw.TextStyle(fontSize: 10),
              maxLines: 4,
            ),
          ],
        ),
      );
    }

    pw.Widget sectionTitle(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        text,
        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
      ),
    );

    final detailTableData = detalleRows
        .map(
          (row) => [
            row['job'] ?? '',
            row['esf'] ?? '',
            row['cil'] ?? '',
            row['eje'] ?? '',
          ],
        )
        .toList(growable: false);

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          pw.Text(
            'EVIDENCIA DE ENTREGA A CLIENTE',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            ordId.isEmpty ? 'ORD entregada' : 'ORD $ordId',
            style: const pw.TextStyle(fontSize: 11),
          ),
          if (folioEntrega.isNotEmpty)
            pw.Text(
              'Folio de entrega: $folioEntrega',
              style: const pw.TextStyle(fontSize: 11),
            ),
          pw.SizedBox(height: 12),
          sectionTitle('Cabecera'),
          pw.Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              field('ID ORD', ordId, width: 165),
              field('Fch creación', createdAt, width: 165),
              field('IDFOL', idfol, width: 165),
              field('Folio entrega', folioEntrega, width: 165),
              field('Cliente', cliente, width: 165),
              field('Razón social receptor', receptor, width: 250),
              field('Artículo', articulo, width: 165),
              field('Descripción artículo', descripcion, width: 250),
              field('Piezas', piezas, width: 90),
              field('Tipo', tipo, width: 140),
              field('Laboratorio', laboratorio, width: 180),
              field('Estado flujo', flujo, width: 250),
              field('Fecha entrega', fechaEntrega, width: 165),
              field('HR_ENT', hrEnt, width: 120),
              field('Comentarios', comentarios, width: 515),
            ],
          ),
          pw.SizedBox(height: 16),
          sectionTitle('Detalle de graduación'),
          if (detailTableData.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text('Sin detalle registrado.'),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const ['JOB', 'ESF', 'CIL', 'EJE'],
              data: detailTableData,
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 10),
              cellAlignment: pw.Alignment.centerLeft,
              columnWidths: const {
                0: pw.FixedColumnWidth(60),
                1: pw.FixedColumnWidth(90),
                2: pw.FixedColumnWidth(90),
                3: pw.FixedColumnWidth(90),
              },
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
            ),
          pw.SizedBox(height: 16),
          sectionTitle('Firma del cliente'),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Firma capturada en entrega a cliente',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Container(
                  height: 170,
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Image(firmaImage, fit: pw.BoxFit.contain),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return doc;
  }

  Future<void> _printCambioMermaFormato({
    required _OrdCambioMermaMode mode,
    required OrdenTrabajoCambioMermaContext contextData,
  }) async {
    final doc = _buildCambioMermaFormatoPdf(
      mode: mode,
      contextData: contextData,
    );
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    await Printing.layoutPdf(
      name:
          'ord_${mode == _OrdCambioMermaMode.cambioMaterial ? 'cambio' : 'merma'}_$y$m$d-$hh$mm.pdf',
      onLayout: (_) => doc.save(),
    );
  }

  Future<void> _printCambioMermaSaldo({
    required _OrdCambioMermaMode mode,
    required OrdenTrabajoCambioMermaContext contextData,
  }) async {
    final doc = _buildCambioMermaSaldoPdf(mode: mode, contextData: contextData);
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    await Printing.layoutPdf(
      name:
          'saldo_${mode == _OrdCambioMermaMode.cambioMaterial ? 'cambio' : 'merma'}_$y$m$d-$hh$mm.pdf',
      onLayout: (_) => doc.save(),
    );
  }

  pw.Document _buildCambioMermaFormatoPdf({
    required _OrdCambioMermaMode mode,
    required OrdenTrabajoCambioMermaContext contextData,
  }) {
    final original = contextData.original;
    final draft = contextData.draft;
    final doc = pw.Document();
    final title = mode == _OrdCambioMermaMode.cambioMaterial
        ? 'FORMATO CAMBIO DE MATERIAL'
        : 'FORMATO DE MERMA';
    final totalOriginalContable =
        _toNum(original['TOTAL_CONTABLE']) ?? contextData.totalOriginal;
    final totalNuevoContable =
        _toNum(draft['TOTAL_CONTABLE']) ?? contextData.totalNuevo;
    final subtotalOriginalContable =
        _toNum(original['SUBTOTAL_CONTABLE']) ?? contextData.subtotalOriginal;
    final subtotalNuevoContable =
        _toNum(draft['SUBTOTAL_CONTABLE']) ?? contextData.subtotalNuevo;
    final ivaOriginalContable =
        _toNum(original['IVA_CONTABLE']) ?? contextData.ivaOriginal;
    final ivaNuevoContable =
        _toNum(draft['IVA_CONTABLE']) ?? contextData.ivaNuevo;

    pw.Widget row(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 150,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(child: pw.Text(value.isEmpty ? 'N/D' : value)),
        ],
      ),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          row('ORD original', _textOf(original['IORD'])),
          row('Nueva ORD', _textOf(draft['NVA_IORD'])),
          row('Cliente', _textOf(original['NCLIENTE'])),
          row('Artículo original', _textOf(original['ART'])),
          row('Descripción original', _textOf(original['DES'])),
          row('Artículo nuevo', _textOf(draft['ART'])),
          row('Descripción nueva', _textOf(draft['DES'])),
          row('CTD original', _money(_toNum(original['CTD']) ?? 0)),
          row('CTD_C_M', _money(_toNum(original['CTD_C_M']) ?? 0)),
          row(
            'Motivo',
            _textOf(original['MOTR'], fallback: _textOf(draft['MOTIVO'])),
          ),
          row('Laboratorio', _textOf(draft['LABOR'])),
          row('PVTAT base', _money(_toNum(original['PVTAT_BASE']) ?? 0)),
          row('Origen precio original', contextData.originalPriceSource),
          row('PVTA nuevo', _money(_toNum(draft['PVTA']) ?? 0)),
          row('Origen precio nuevo', contextData.newPriceSource),
          row('Subtotal original', _money(contextData.subtotalOriginal)),
          row('IVA original', _money(contextData.ivaOriginal)),
          row('Total original', _money(contextData.totalOriginal)),
          row('Subtotal nuevo', _money(contextData.subtotalNuevo)),
          row('IVA nuevo', _money(contextData.ivaNuevo)),
          row('Total nuevo', _money(contextData.totalNuevo)),
          row(
            'Subtotal original afectación contable',
            _money(subtotalOriginalContable),
          ),
          row('IVA original afectación contable', _money(ivaOriginalContable)),
          row(
            'Total original afectación contable',
            _money(totalOriginalContable),
          ),
          row(
            'Subtotal nuevo afectación contable',
            _money(subtotalNuevoContable),
          ),
          row('IVA nuevo afectación contable', _money(ivaNuevoContable)),
          row('Total nuevo afectación contable', _money(totalNuevoContable)),
          row(
            'Diferencia económica autorizada',
            _money(contextData.diferenciaEconomica),
          ),
          if (contextData.priceDifferenceMessage.trim().isNotEmpty)
            row(
              'Motivo de diferencia',
              contextData.priceDifferenceMessage.trim(),
            ),
          if (contextData.originalPriceWarning.trim().isNotEmpty)
            row(
              'Advertencia de precio',
              contextData.originalPriceWarning.trim(),
            ),
          row('REEORD original', _textOf(original['REEORD'])),
          row('Autorizó', _textOf(original['USR_AUT_CYM'])),
          row('Fecha autorización', _fmtDate(_toDate(original['FCN_AUT_CYM']))),
          row('Comentarios', _textOf(original['COMAD'])),
        ],
      ),
    );
    return doc;
  }

  pw.Document _buildCambioMermaSaldoPdf({
    required _OrdCambioMermaMode mode,
    required OrdenTrabajoCambioMermaContext contextData,
  }) {
    final original = contextData.original;
    final draft = contextData.draft;
    final doc = pw.Document();
    final diff = contextData.diferenciaEconomica;
    final totalOriginalContable =
        _toNum(original['TOTAL_CONTABLE']) ?? contextData.totalOriginal;
    final totalNuevoContable =
        _toNum(draft['TOTAL_CONTABLE']) ?? contextData.totalNuevo;
    final tipoSaldo = diff > 0
        ? 'SALDO EN CONTRA DEL CLIENTE'
        : diff < 0
        ? 'SALDO A FAVOR DEL CLIENTE'
        : 'SIN DIFERENCIA ECONOMICA';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          pw.Text(
            mode == _OrdCambioMermaMode.cambioMaterial
                ? 'FORMATO DE SALDO POR CAMBIO DE MATERIAL'
                : 'FORMATO DE SALDO POR MERMA',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            tipoSaldo,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 16),
          pw.Text('ORD original: ${_textOf(original['IORD'])}'),
          pw.Text('Nueva ORD: ${_textOf(draft['NVA_IORD'])}'),
          pw.Text('Cliente: ${_textOf(original['NCLIENTE'])}'),
          pw.Text('Artículo original: ${_textOf(original['ART'])}'),
          pw.Text('Artículo nuevo: ${_textOf(draft['ART'])}'),
          pw.Text(
            'Total original afectación contable: ${_money(totalOriginalContable)}',
          ),
          pw.Text(
            'Total nuevo afectación contable: ${_money(totalNuevoContable)}',
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black),
            ),
            child: pw.Text(
              'Diferencia económica autorizada: ${_money(diff)}',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text('Autorizó: ${_textOf(original['USR_AUT_CYM'])}'),
          pw.Text(
            'Fecha autorización: ${_fmtDate(_toDate(original['FCN_AUT_CYM']))}',
          ),
        ],
      ),
    );
    return doc;
  }

  Future<void> _doEnviar() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doEnviarSeleccionados(selectedIords);
      return;
    }
    await _showEnviarRelacionDialog();
  }

  Future<void> _doAsignar() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doAsignarSeleccionados(selectedIords);
      return;
    }
    await _showAsignarRelacionDialog();
  }

  Future<void> _doTrabajoTerminado() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doTrabajoTerminadoSeleccionados(selectedIords);
      return;
    }
    await _showTrabajoTerminadoRelacionDialog();
  }

  Future<void> _doRegresarIncidencia() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doRegresarIncidenciaSeleccionados(selectedIords);
      return;
    }
    await _showRegresarIncidenciaRelacionDialog();
  }

  Future<void> _doRegresarTienda() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doRegresarTiendaSeleccionados(selectedIords);
      return;
    }
    await _showRegresarTiendaRelacionDialog();
  }

  Future<void> _doAsignarLaboratorio() async {
    final panel = ref.read(_panelProvider).valueOrNull;
    if (panel == null) {
      _showError(
        'No hay datos del panel disponibles para asignar laboratorio.',
      );
      return;
    }
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isEmpty) {
      _showError('Selecciona una o más ORDs para asignar laboratorio.');
      return;
    }
    final selectedRows = panel.items
        .where((row) => _selectedIords.contains(row.iord))
        .toList(growable: false);
    if (selectedRows.isEmpty) {
      _showError('No se encontraron ORDs seleccionadas en la grilla actual.');
      return;
    }

    final sucs = selectedRows
        .map((row) => row.suc.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet();
    if (sucs.length > 1) {
      _showError(
        'Para asignación masiva de laboratorio, selecciona ORDs de una sola sucursal.',
      );
      return;
    }
    final suc = sucs.isEmpty ? '' : sucs.first;
    final laboratorios = panel.laboratorios
        .where((item) => item.id > 0)
        .where(
          (item) =>
              suc.isEmpty ||
              item.suc.trim().isEmpty ||
              item.suc.trim().toUpperCase() == suc,
        )
        .toList(growable: false);
    if (laboratorios.isEmpty) {
      _showError(
        'No hay laboratorios disponibles para la sucursal seleccionada.',
      );
      return;
    }

    final selectedLabor = await _selectLaboratorioDialog(laboratorios);
    if (selectedLabor == null) return;

    final confirm = await _confirmAsignarLaboratorio(
      selectedIords.length,
      selectedLabor.lab,
    );
    if (confirm != true) return;

    await _executeAction(
      () => ref
          .read(ordenesTrabajoApiProvider)
          .asignarLaboratorioLote(selectedIords, labor: selectedLabor.id),
    );
  }

  Future<void> _doEnviarSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final confirm = await _confirmEnviarAmaqBisel(iords.length);
    if (confirm != true) return;

    await _executeAction(
      () => ref.read(ordenesTrabajoApiProvider).enviarLote(iords),
    );
  }

  Future<void> _doAsignarSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final panel = ref.read(_panelProvider).valueOrNull;
    if (panel == null) {
      _showError('No hay datos del panel disponibles para asignar.');
      return;
    }
    final selectedRows = panel.items
        .where((row) => _selectedIords.contains(row.iord))
        .toList(growable: false);
    if (selectedRows.isEmpty) {
      _showError(
        'No se identificaron ORDs seleccionadas para asignar colaborador.',
      );
      return;
    }

    final preferredSuc = () {
      try {
        return _resolveColaboradorSucForPanelRows(
          selectedRows,
          panel.laboratorios,
        );
      } on StateError catch (e) {
        _showError(_stateErrorText(e));
        return null;
      }
    }();
    if (preferredSuc == null) return;
    final colaborador = await _selectColaboradorDialog(sucHint: preferredSuc);
    if (colaborador == null) return;
    final confirm = await _confirmAsignarAColaborador(
      iords.length,
      colaborador.label,
    );
    if (confirm != true) return;

    await _executeAction(
      () => ref
          .read(ordenesTrabajoApiProvider)
          .asignarLote(iords, idopv: colaborador.idopv),
    );
  }

  Future<bool?> _confirmEnviarAmaqBisel(int total) {
    return _confirmCambioEstatus(
      title: 'Confirmar envío a taller',
      targetStatus:
          '5 (ENTREGADA A MAQ O BISEL, laboratorio interno) o 9 (PENDIENTE RECIBIR EN ANALISTA, laboratorio externo)',
      total: total,
      extraMessage: 'Requiere laboratorio asignado en cada ORD.',
    );
  }

  Future<bool?> _confirmAnular(int total, {String? motivo}) {
    return _confirmCambioEstatus(
      title: 'Confirmar anulación de ORDs',
      targetStatus: '4 (ANULADA)',
      total: total,
      extraMessage: (motivo ?? '').trim().isEmpty
          ? null
          : 'Motivo: ${motivo!.trim()}',
    );
  }

  Future<bool?> _confirmRecibirATaller(int total) {
    return _confirmCambioEstatus(
      title: 'Confirmar recepción en taller',
      targetStatus:
          '7 (RECIBIDA A TALLER, laboratorio interno) o 10 (PENDIENTE ENTREGA A CLIENTE, laboratorio externo)',
      total: total,
    );
  }

  Future<bool?> _confirmEntregarCliente(int total) {
    return _confirmCambioEstatus(
      title: 'Confirmar entrega de ORDs',
      targetStatus: '11 (ENTREGADA A CLIENTE)',
      total: total,
    );
  }

  Future<bool?> _confirmAsignarAColaborador(
    int total,
    String colaboradorLabel,
  ) {
    return _confirmCambioEstatus(
      title: 'Confirmar asignación a colaborador',
      targetStatus: '8 (ASIGNADA)',
      total: total,
      extraMessage: 'Colaborador: $colaboradorLabel',
    );
  }

  Future<bool?> _confirmTrabajoTerminado(int total) {
    return _confirmCambioEstatus(
      title: 'Confirmar trabajo terminado',
      targetStatus: '9 (TRABAJO TERMINADO)',
      total: total,
    );
  }

  Future<bool?> _confirmRegresarIncidencia(int total, {String? motivoLabel}) {
    return _confirmCambioEstatus(
      title: 'Confirmar regreso por incidencia',
      targetStatus: '9 (PENDIENTE RECIBIR EN ANALISTA)',
      total: total,
      extraMessage: [
        if ((motivoLabel ?? '').trim().isNotEmpty)
          'Motivo: ${motivoLabel!.trim()}',
        'Solo aplica para ORDs en estatus 8 con colaborador asignado.',
      ].join('\n'),
    );
  }

  Future<bool?> _confirmRegresarTienda(int total) {
    return _confirmCambioEstatus(
      title: 'Confirmar recepción en tienda',
      targetStatus:
          'Derivada de merma: padre con entrega 11 -> 10; padre sin entrega 11 -> 9.2. No derivada: TIPOM=1 -> 9.1, TIPOM=2 -> 9.2.',
      total: total,
    );
  }

  Future<bool?> _confirmAsignarLaboratorio(int total, String laboratorioLabel) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar asignación de laboratorio'),
        content: Text(
          'Se asignará el laboratorio "$laboratorioLabel" a $total ORD${total == 1 ? '' : 's'}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmCambioEstatus({
    required String title,
    required String targetStatus,
    required int total,
    String? extraMessage,
  }) {
    final suffix = total == 1 ? '' : 's';
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(
          [
            'Se cambiará ESTSEGU a $targetStatus para $total ORD$suffix.',
            if ((extraMessage ?? '').trim().isNotEmpty) extraMessage!.trim(),
            '¿Deseas continuar?',
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  Future<void> _doRecibirSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final confirm = await _confirmRecibirATaller(iords.length);
    if (confirm != true) return;

    await _executeAction(
      () => ref.read(ordenesTrabajoApiProvider).recibirLote(iords),
    );
  }

  Future<void> _doEntregarSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final confirm = await _confirmEntregarCliente(iords.length);
    if (confirm != true) return;

    await _executeAction(
      () => ref.read(ordenesTrabajoApiProvider).entregarLote(iords),
    );
  }

  Future<void> _doTrabajoTerminadoSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final confirm = await _confirmTrabajoTerminado(iords.length);
    if (confirm != true) return;
    await _executeAction(
      () => ref.read(ordenesTrabajoApiProvider).trabajoTerminadoLote(iords),
    );
  }

  Future<void> _doRegresarIncidenciaSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final motivo = await _selectIncidenciaOptionDialog();
    if (motivo == null) return;
    final confirm = await _confirmRegresarIncidencia(
      iords.length,
      motivoLabel: motivo.label,
    );
    if (confirm != true) return;
    await _executeAction(
      () => ref
          .read(ordenesTrabajoApiProvider)
          .regresarIncidenciaLote(iords, tipom: motivo.id),
    );
  }

  Future<void> _doRegresarTiendaSeleccionados(List<String> iords) async {
    if (iords.isEmpty) return;
    final confirm = await _confirmRegresarTienda(iords.length);
    if (confirm != true) return;
    await _executeAction(
      () => ref.read(ordenesTrabajoApiProvider).regresarTiendaLote(iords),
    );
  }

  Future<void> _showEnviarRelacionDialog() {
    return _showRelacionDialog(
      _RelacionDialogConfig(
        title: 'ORDs: Enviar a taller',
        helperText:
            'Captura o escanea una ORD para validarla en estatus 3 (NUEVA AUTORIZADA), con laboratorio asignado, y relacionarla en appstate. Al enviar: interno 3 -> 5, externo 3 -> 9.',
        submitLabel: 'Enviar a taller',
        submitIcon: Icons.outbound,
        emptySubmitError: 'No hay ORDs relacionadas para enviar.',
        validateFallbackError:
            'No se pudo validar la ORD. Debe estar en estatus 3 y tener laboratorio asignado.',
        executeFallbackError: 'No se pudo enviar las ORDs.',
        relacionProvider: ordenesTrabajoEnviarRelacionProvider,
        validateOrd: (code) => ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdEnviar(code, suc: _resolveRequestedSucForOps()),
        executeLote: (iords) =>
            ref.read(ordenesTrabajoApiProvider).enviarLote(iords),
        confirmAction: _confirmEnviarAmaqBisel,
      ),
    );
  }

  Future<void> _showRecibirRelacionDialog() {
    return _showRelacionDialog(
      _RelacionDialogConfig(
        title: 'ORDs: Recibir en taller',
        helperText:
            'Captura o escanea una ORD para validarla en estatus 5 (interno) o 9 (externo) y relacionarla en appstate. Recepción aplica 5 -> 7 en laboratorio interno y 9 -> 10 en laboratorio externo.\n\n$_recibirRolHint',
        submitLabel: 'Recibir en taller',
        submitIcon: Icons.move_to_inbox,
        emptySubmitError: 'No hay ORDs relacionadas para recibir en taller.',
        validateFallbackError:
            'No se pudo validar la ORD. Debe estar en estatus 5 (interno) o 9 (externo).',
        executeFallbackError: 'No se pudo recibir las ORDs en taller.',
        relacionProvider: ordenesTrabajoRecibirRelacionProvider,
        validateOrd: (code) => ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdRecibir(code, suc: _resolveRequestedSucForOps()),
        executeLote: (iords) =>
            ref.read(ordenesTrabajoApiProvider).recibirLote(iords),
        confirmAction: _confirmRecibirATaller,
      ),
    );
  }

  Future<void> _showEntregarRelacionDialog() {
    return _showRelacionDialog(
      _RelacionDialogConfig(
        title: 'ORDs: Entregar a cliente',
        helperText:
            'Captura o escanea una ORD para validarla en estatus 10 (REGRESADO A TIENDA) y relacionarla en appstate.',
        submitLabel: 'Entregar a cliente',
        submitIcon: Icons.handshake,
        emptySubmitError: 'No hay ORDs relacionadas para entregar a cliente.',
        validateFallbackError:
            'No se pudo validar la ORD. Debe estar en estatus 10.',
        executeFallbackError: 'No se pudo entregar las ORDs a cliente.',
        relacionProvider: ordenesTrabajoEntregarRelacionProvider,
        validateOrd: (code) => ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdEntregar(code, suc: _resolveRequestedSucForOps()),
        executeLote: (iords) =>
            ref.read(ordenesTrabajoApiProvider).entregarLote(iords),
        confirmAction: _confirmEntregarCliente,
      ),
    );
  }

  Future<void> _showTrabajoTerminadoRelacionDialog() {
    return _showRelacionDialog(
      _RelacionDialogConfig(
        title: 'ORDs: Trabajo terminado',
        helperText:
            'Captura o escanea una ORD para validarla en estatus 8 (ASIGNADA) y relacionarla en appstate.',
        submitLabel: 'Trabajo terminado',
        submitIcon: Icons.task_alt,
        emptySubmitError: 'No hay ORDs relacionadas para trabajo terminado.',
        validateFallbackError:
            'No se pudo validar la ORD. Debe estar en estatus 8.',
        executeFallbackError: 'No se pudo marcar trabajo terminado.',
        relacionProvider: ordenesTrabajoTrabajoTerminadoRelacionProvider,
        validateOrd: (code) => ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdTrabajoTerminado(
              code,
              suc: _resolveRequestedSucForOps(),
            ),
        executeLote: (iords) =>
            ref.read(ordenesTrabajoApiProvider).trabajoTerminadoLote(iords),
        confirmAction: _confirmTrabajoTerminado,
      ),
    );
  }

  Future<void> _showRegresarIncidenciaRelacionDialog() {
    return _showRelacionDialogIncidencia();
  }

  Future<void> _showRegresarTiendaRelacionDialog() {
    return _showRelacionDialog(
      _RelacionDialogConfig(
        title: 'ORDs: Recibir en tienda',
        helperText:
            'Captura o escanea una ORD para validarla en estatus 9 y relacionarla en appstate para recibirla en tienda. En ORD derivada de merma: padre con entrega 11 -> 10; padre sin entrega 11 -> 9.2. No derivada: TIPOM=1 -> 9.1, TIPOM=2 -> 9.2.',
        submitLabel: 'Recibir en tienda',
        submitIcon: Icons.storefront_outlined,
        emptySubmitError: 'No hay ORDs relacionadas para recibir en tienda.',
        validateFallbackError:
            'No se pudo validar la ORD. Debe estar en estatus 9.',
        executeFallbackError: 'No se pudo recibir las ORDs en tienda.',
        relacionProvider: ordenesTrabajoRegresarTiendaRelacionProvider,
        validateOrd: (code) => ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdRegresarTienda(code, suc: _resolveRequestedSucForOps()),
        executeLote: (iords) =>
            ref.read(ordenesTrabajoApiProvider).regresarTiendaLote(iords),
        confirmAction: _confirmRegresarTienda,
      ),
    );
  }

  Future<void> _showAsignarRelacionDialog() async {
    _ordEnviarCtrl.clear();
    var processing = false;
    var loadingCollaborators = false;
    String? colaboradorId;
    String? colaboradorSuc;
    List<OrdenTrabajoColaboradorOption> colaboradores =
        const <OrdenTrabajoColaboradorOption>[];
    final panel = ref.read(_panelProvider).valueOrNull;
    final laboratoriosPanel =
        panel?.laboratorios ?? const <OrdenTrabajoLaboratorioOption>[];

    Future<void> syncCollaboratorsForRelations({
      required NavigatorState dialogNavigator,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
      bool forceReload = false,
    }) async {
      final relaciones = dialogRef.read(ordenesTrabajoAsignarRelacionProvider);
      if (relaciones.isEmpty) {
        if (!dialogNavigator.mounted) return;
        setDialogState(() {
          colaboradores = const <OrdenTrabajoColaboradorOption>[];
          colaboradorId = null;
          colaboradorSuc = null;
          loadingCollaborators = false;
        });
        return;
      }
      String nextSuc;
      try {
        nextSuc =
            _resolveColaboradorSucForRelacionRows(
              relaciones,
              laboratoriosPanel,
            ) ??
            '';
      } on StateError catch (e) {
        _showError(_stateErrorText(e));
        if (!dialogNavigator.mounted) return;
        setDialogState(() {
          colaboradores = const <OrdenTrabajoColaboradorOption>[];
          colaboradorId = null;
          colaboradorSuc = null;
          loadingCollaborators = false;
        });
        return;
      }
      if (nextSuc.isEmpty) {
        _showError(
          'No se pudo determinar la sucursal del laboratorio para asignar colaborador.',
        );
        return;
      }
      if (!forceReload &&
          !loadingCollaborators &&
          colaboradorSuc == nextSuc &&
          colaboradores.isNotEmpty) {
        return;
      }
      if (loadingCollaborators) return;
      setDialogState(() => loadingCollaborators = true);
      try {
        final items = await ref
            .read(ordenesTrabajoApiProvider)
            .fetchAsignarColaboradores(nextSuc);
        if (!dialogNavigator.mounted) return;
        setDialogState(() {
          colaboradorSuc = nextSuc;
          colaboradores = items;
          if (!colaboradores.any((item) => item.idopv == colaboradorId)) {
            colaboradorId = colaboradores.isEmpty
                ? null
                : colaboradores.first.idopv;
          }
        });
      } catch (e) {
        _showError(
          apiErrorMessage(e, fallback: 'No se pudo cargar colaboradores.'),
        );
      } finally {
        if (dialogNavigator.mounted) {
          setDialogState(() => loadingCollaborators = false);
        }
      }
    }

    Future<void> addOrd({
      required BuildContext dialogContext,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
      String? codeOverride,
    }) async {
      final code = (codeOverride ?? _ordEnviarCtrl.text).trim();
      final dialogNavigator = Navigator.of(dialogContext);
      if (code.isEmpty) {
        _showError('Digita o escanea una ORD para continuar.');
        return;
      }
      if (processing) return;
      setDialogState(() => processing = true);
      try {
        final item = await ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdAsignar(code, suc: _resolveRequestedSucForOps());
        final current = dialogRef.read(ordenesTrabajoAsignarRelacionProvider);
        final exists = current.any(
          (row) =>
              row.iord.trim().toUpperCase() == item.iord.trim().toUpperCase(),
        );
        if (exists) {
          _showError('La ORD ${item.iord} ya está relacionada.');
          return;
        }
        final nextRelaciones = [...current, item];
        try {
          _resolveColaboradorSucForRelacionRows(
            nextRelaciones,
            laboratoriosPanel,
          );
        } on StateError catch (e) {
          _showError(_stateErrorText(e));
          return;
        }
        dialogRef.read(ordenesTrabajoAsignarRelacionProvider.notifier).state =
            nextRelaciones;
        _ordEnviarCtrl.clear();
        await syncCollaboratorsForRelations(
          dialogNavigator: dialogNavigator,
          dialogRef: dialogRef,
          setDialogState: setDialogState,
          forceReload: true,
        );
      } catch (e) {
        _showError(
          apiErrorMessage(
            e,
            fallback:
                'No se pudo validar la ORD. Debe estar en estatus 7 (RECIBIDA A TALLER).',
          ),
        );
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => processing = false);
        }
      }
    }

    Future<void> executeAsignar({
      required BuildContext dialogContext,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
    }) async {
      if (processing) return;
      final relaciones = dialogRef.read(ordenesTrabajoAsignarRelacionProvider);
      if (relaciones.isEmpty) {
        _showError('No hay ORDs relacionadas para asignar.');
        return;
      }
      if ((colaboradorId ?? '').trim().isEmpty) {
        _showError('Selecciona un colaborador para continuar.');
        return;
      }
      final selectedColab = colaboradores.where(
        (item) => item.idopv == colaboradorId,
      );
      final colabLabel = selectedColab.isEmpty
          ? colaboradorId!.trim()
          : selectedColab.first.label;
      final confirm = await _confirmAsignarAColaborador(
        relaciones.length,
        colabLabel,
      );
      if (confirm != true) return;

      setDialogState(() => processing = true);
      try {
        final result = await ref
            .read(ordenesTrabajoApiProvider)
            .asignarLote(
              relaciones.map((item) => item.iord).toList(growable: false),
              idopv: colaboradorId!,
            );
        dialogRef.read(ordenesTrabajoAsignarRelacionProvider.notifier).state =
            const <OrdenTrabajoEnviarRelacionItem>[];
        if (dialogContext.mounted) {
          Navigator.of(dialogContext).pop();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isEmpty
                  ? 'ORDs asignadas correctamente.'
                  : result.message,
            ),
          ),
        );
        await _reload();
      } catch (e) {
        _showError(
          apiErrorMessage(e, fallback: 'No se pudo asignar las ORDs.'),
        );
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => processing = false);
        }
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Consumer(
          builder: (dialogContext, dialogRef, _) {
            final relaciones = dialogRef.watch(
              ordenesTrabajoAsignarRelacionProvider,
            );
            if (!loadingCollaborators &&
                relaciones.isNotEmpty &&
                (colaboradorSuc == null || colaboradores.isEmpty)) {
              unawaited(
                syncCollaboratorsForRelations(
                  dialogNavigator: Navigator.of(dialogContext),
                  dialogRef: dialogRef,
                  setDialogState: setDialogState,
                ),
              );
            }
            final colaboradorScopeText = colaboradorSuc == null
                ? 'Agrega una ORD con laboratorio asignado para cargar colaboradores.'
                : 'Colaboradores disponibles para la sucursal $colaboradorSuc.';
            final selectedColaboradorId =
                colaboradores.any((item) => item.idopv == colaboradorId)
                ? colaboradorId
                : null;
            return AlertDialog(
              title: const Text('Asignar ORDs a colaborador'),
              content: SizedBox(
                width: 1050,
                height: 500,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Captura o escanea una ORD para validarla en estatus 7 (RECIBIDA A TALLER) y asignar colaborador.',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      colaboradorScopeText,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ordEnviarCtrl,
                            autofocus: true,
                            enabled: !processing,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: 'ORD',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => addOrd(
                              dialogContext: dialogContext,
                              dialogRef: dialogRef,
                              setDialogState: setDialogState,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: processing
                              ? null
                              : () async {
                                  final scanned =
                                      await _captureCodeWithCamera();
                                  if (!dialogContext.mounted) return;
                                  if (scanned == null ||
                                      scanned.trim().isEmpty) {
                                    return;
                                  }
                                  await addOrd(
                                    dialogContext: dialogContext,
                                    dialogRef: dialogRef,
                                    setDialogState: setDialogState,
                                    codeOverride: scanned,
                                  );
                                },
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Escanear'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'asignar-colab-${colaboradorSuc ?? 'NONE'}-${selectedColaboradorId ?? 'NONE'}',
                      ),
                      initialValue: selectedColaboradorId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: colaboradorSuc == null
                            ? 'Colaborador a asignar'
                            : 'Colaborador a asignar ($colaboradorSuc)',
                        border: const OutlineInputBorder(),
                      ),
                      items: colaboradores
                          .map(
                            (item) => DropdownMenuItem<String>(
                              value: item.idopv,
                              child: Text(
                                '${item.idopv} - ${item.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged:
                          processing ||
                              loadingCollaborators ||
                              colaboradores.isEmpty
                          ? null
                          : (value) =>
                                setDialogState(() => colaboradorId = value),
                    ),
                    if (loadingCollaborators) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'ORDs relacionadas (no editables)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: relaciones.isEmpty
                          ? const Center(child: Text('Sin ORDs relacionadas.'))
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SingleChildScrollView(
                                child: DataTable(
                                  columns: const [
                                    DataColumn(label: Text('ORD')),
                                    DataColumn(label: Text('Cliente')),
                                    DataColumn(label: Text('Nombre cliente')),
                                    DataColumn(label: Text('Articulo')),
                                    DataColumn(label: Text('Descripcion')),
                                    DataColumn(label: Text('Cantidad')),
                                    DataColumn(label: Text('Acciones')),
                                  ],
                                  rows: relaciones
                                      .map(
                                        (row) => DataRow(
                                          cells: [
                                            DataCell(Text(row.iord)),
                                            DataCell(Text(row.clien)),
                                            DataCell(
                                              SizedBox(
                                                width: 220,
                                                child: Text(row.ncliente),
                                              ),
                                            ),
                                            DataCell(Text(row.art)),
                                            DataCell(
                                              SizedBox(
                                                width: 280,
                                                child: Text(row.descArt),
                                              ),
                                            ),
                                            DataCell(Text(_money(row.ctd))),
                                            DataCell(
                                              IconButton(
                                                tooltip: 'Eliminar ORD',
                                                onPressed: processing
                                                    ? null
                                                    : () {
                                                        final remaining = relaciones
                                                            .where(
                                                              (item) =>
                                                                  item.iord
                                                                      .trim()
                                                                      .toUpperCase() !=
                                                                  row.iord
                                                                      .trim()
                                                                      .toUpperCase(),
                                                            )
                                                            .toList(
                                                              growable: false,
                                                            );
                                                        dialogRef
                                                                .read(
                                                                  ordenesTrabajoAsignarRelacionProvider
                                                                      .notifier,
                                                                )
                                                                .state =
                                                            remaining;
                                                        unawaited(
                                                          syncCollaboratorsForRelations(
                                                            dialogNavigator:
                                                                Navigator.of(
                                                                  dialogContext,
                                                                ),
                                                            dialogRef:
                                                                dialogRef,
                                                            setDialogState:
                                                                setDialogState,
                                                            forceReload: true,
                                                          ),
                                                        );
                                                      },
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  color: Colors.redAccent,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: processing
                      ? null
                      : () {
                          _ordEnviarCtrl.clear();
                          dialogRef
                                  .read(
                                    ordenesTrabajoAsignarRelacionProvider
                                        .notifier,
                                  )
                                  .state =
                              const <OrdenTrabajoEnviarRelacionItem>[];
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: processing
                      ? null
                      : () {
                          _ordEnviarCtrl.clear();
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Cerrar'),
                ),
                ElevatedButton.icon(
                  onPressed: processing || relaciones.isEmpty
                      ? null
                      : () => executeAsignar(
                          dialogContext: dialogContext,
                          dialogRef: dialogRef,
                          setDialogState: setDialogState,
                        ),
                  icon: const Icon(Icons.assignment_ind),
                  label: const Text('Asignar'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showRelacionDialog(_RelacionDialogConfig config) async {
    _ordEnviarCtrl.clear();
    var processing = false;

    Future<void> addOrd({
      required BuildContext dialogContext,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
      String? codeOverride,
    }) async {
      final code = (codeOverride ?? _ordEnviarCtrl.text).trim();
      if (code.isEmpty) {
        _showError('Digita o escanea una ORD para continuar.');
        return;
      }
      if (processing) return;
      setDialogState(() => processing = true);
      try {
        final item = await config.validateOrd(code);
        final current = dialogRef.read(config.relacionProvider);
        final exists = current.any(
          (row) =>
              row.iord.trim().toUpperCase() == item.iord.trim().toUpperCase(),
        );
        if (exists) {
          _showError('La ORD ${item.iord} ya está relacionada.');
          return;
        }
        dialogRef.read(config.relacionProvider.notifier).state = [
          ...current,
          item,
        ];
        _ordEnviarCtrl.clear();
      } catch (e) {
        _showError(apiErrorMessage(e, fallback: config.validateFallbackError));
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => processing = false);
        }
      }
    }

    Future<void> ejecutarRelacionadas({
      required BuildContext dialogContext,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
    }) async {
      if (processing) return;
      final relaciones = dialogRef.read(config.relacionProvider);
      if (relaciones.isEmpty) {
        _showError(config.emptySubmitError);
        return;
      }
      final confirm = await config.confirmAction(relaciones.length);
      if (confirm != true) return;

      setDialogState(() => processing = true);
      try {
        final result = await config.executeLote(
          relaciones.map((item) => item.iord).toList(growable: false),
        );
        dialogRef.read(config.relacionProvider.notifier).state =
            const <OrdenTrabajoEnviarRelacionItem>[];
        if (dialogContext.mounted) {
          Navigator.of(dialogContext).pop();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isEmpty
                  ? 'ORDs procesadas correctamente.'
                  : result.message,
            ),
          ),
        );
        await _reload();
      } catch (e) {
        _showError(apiErrorMessage(e, fallback: config.executeFallbackError));
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => processing = false);
        }
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Consumer(
          builder: (dialogContext, dialogRef, _) {
            final relaciones = dialogRef.watch(config.relacionProvider);
            return AlertDialog(
              title: Text(config.title),
              content: SizedBox(
                width: 1050,
                height: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(config.helperText),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ordEnviarCtrl,
                            autofocus: true,
                            enabled: !processing,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: 'ORD',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => addOrd(
                              dialogContext: dialogContext,
                              dialogRef: dialogRef,
                              setDialogState: setDialogState,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: processing
                              ? null
                              : () async {
                                  final scanned =
                                      await _captureCodeWithCamera();
                                  if (!dialogContext.mounted) return;
                                  if (scanned == null ||
                                      scanned.trim().isEmpty) {
                                    return;
                                  }
                                  await addOrd(
                                    dialogContext: dialogContext,
                                    dialogRef: dialogRef,
                                    setDialogState: setDialogState,
                                    codeOverride: scanned,
                                  );
                                },
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Escanear'),
                        ),
                      ],
                    ),
                    if (processing) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'ORDs relacionadas (no editables)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: relaciones.isEmpty
                          ? const Center(child: Text('Sin ORDs relacionadas.'))
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SingleChildScrollView(
                                child: DataTable(
                                  columns: const [
                                    DataColumn(label: Text('ORD')),
                                    DataColumn(label: Text('Cliente')),
                                    DataColumn(label: Text('Nombre cliente')),
                                    DataColumn(label: Text('Articulo')),
                                    DataColumn(label: Text('Descripcion')),
                                    DataColumn(label: Text('Cantidad')),
                                    DataColumn(label: Text('Acciones')),
                                  ],
                                  rows: relaciones
                                      .map(
                                        (row) => DataRow(
                                          cells: [
                                            DataCell(Text(row.iord)),
                                            DataCell(Text(row.clien)),
                                            DataCell(
                                              SizedBox(
                                                width: 220,
                                                child: Text(row.ncliente),
                                              ),
                                            ),
                                            DataCell(Text(row.art)),
                                            DataCell(
                                              SizedBox(
                                                width: 280,
                                                child: Text(row.descArt),
                                              ),
                                            ),
                                            DataCell(Text(_money(row.ctd))),
                                            DataCell(
                                              IconButton(
                                                tooltip: 'Eliminar ORD',
                                                onPressed: processing
                                                    ? null
                                                    : () {
                                                        dialogRef
                                                            .read(
                                                              config
                                                                  .relacionProvider
                                                                  .notifier,
                                                            )
                                                            .state = relaciones
                                                            .where(
                                                              (item) =>
                                                                  item.iord
                                                                      .trim()
                                                                      .toUpperCase() !=
                                                                  row.iord
                                                                      .trim()
                                                                      .toUpperCase(),
                                                            )
                                                            .toList(
                                                              growable: false,
                                                            );
                                                      },
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  color: Colors.redAccent,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: processing
                      ? null
                      : () {
                          _ordEnviarCtrl.clear();
                          dialogRef
                                  .read(config.relacionProvider.notifier)
                                  .state =
                              const <OrdenTrabajoEnviarRelacionItem>[];
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: processing
                      ? null
                      : () {
                          _ordEnviarCtrl.clear();
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Cerrar'),
                ),
                ElevatedButton.icon(
                  onPressed: processing || relaciones.isEmpty
                      ? null
                      : () => ejecutarRelacionadas(
                          dialogContext: dialogContext,
                          dialogRef: dialogRef,
                          setDialogState: setDialogState,
                        ),
                  icon: Icon(config.submitIcon),
                  label: Text(config.submitLabel),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showRelacionDialogIncidencia() async {
    _ordEnviarCtrl.clear();
    var processing = false;

    Future<void> addOrd({
      required BuildContext dialogContext,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
      String? codeOverride,
    }) async {
      final code = (codeOverride ?? _ordEnviarCtrl.text).trim();
      if (code.isEmpty) {
        _showError('Digita o escanea una ORD para continuar.');
        return;
      }
      if (processing) return;
      setDialogState(() => processing = true);
      try {
        final item = await ref
            .read(ordenesTrabajoApiProvider)
            .validarOrdRegresarIncidencia(
              code,
              suc: _resolveRequestedSucForOps(),
            );
        final current = dialogRef.read(
          ordenesTrabajoIncidenciaRelacionProvider,
        );
        final exists = current.any(
          (row) =>
              row.iord.trim().toUpperCase() == item.iord.trim().toUpperCase(),
        );
        if (exists) {
          _showError('La ORD ${item.iord} ya está relacionada.');
          return;
        }
        dialogRef
            .read(ordenesTrabajoIncidenciaRelacionProvider.notifier)
            .state = [
          ...current,
          item,
        ];
        _ordEnviarCtrl.clear();
      } catch (e) {
        _showError(
          apiErrorMessage(
            e,
            fallback:
                'No se pudo validar la ORD. Debe estar en estatus 8 y tener colaborador asignado.',
          ),
        );
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => processing = false);
        }
      }
    }

    Future<void> ejecutarRelacionadas({
      required BuildContext dialogContext,
      required WidgetRef dialogRef,
      required StateSetter setDialogState,
    }) async {
      if (processing) return;
      final relaciones = dialogRef.read(
        ordenesTrabajoIncidenciaRelacionProvider,
      );
      if (relaciones.isEmpty) {
        _showError('No hay ORDs relacionadas para regresar por incidencia.');
        return;
      }

      final motivo = await _selectIncidenciaOptionDialog();
      if (motivo == null) return;
      final confirm = await _confirmRegresarIncidencia(
        relaciones.length,
        motivoLabel: motivo.label,
      );
      if (confirm != true) return;

      setDialogState(() => processing = true);
      try {
        final result = await ref
            .read(ordenesTrabajoApiProvider)
            .regresarIncidenciaLote(
              relaciones.map((item) => item.iord).toList(growable: false),
              tipom: motivo.id,
            );
        dialogRef
                .read(ordenesTrabajoIncidenciaRelacionProvider.notifier)
                .state =
            const <OrdenTrabajoEnviarRelacionItem>[];
        if (dialogContext.mounted) {
          Navigator.of(dialogContext).pop();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isEmpty
                  ? 'ORDs procesadas correctamente.'
                  : result.message,
            ),
          ),
        );
        await _reload();
      } catch (e) {
        _showError(
          apiErrorMessage(e, fallback: 'No se pudo regresar por incidencia.'),
        );
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => processing = false);
        }
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Consumer(
          builder: (dialogContext, dialogRef, _) {
            final relaciones = dialogRef.watch(
              ordenesTrabajoIncidenciaRelacionProvider,
            );
            return AlertDialog(
              title: const Text('ORDs: Regresar por incidencia'),
              content: SizedBox(
                width: 1050,
                height: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Captura o escanea una ORD para validarla en estatus 8 (ASIGNADA), con colaborador asignado, y relacionarla en appstate.',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ordEnviarCtrl,
                            autofocus: true,
                            enabled: !processing,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: 'ORD',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => addOrd(
                              dialogContext: dialogContext,
                              dialogRef: dialogRef,
                              setDialogState: setDialogState,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: processing
                              ? null
                              : () async {
                                  final scanned =
                                      await _captureCodeWithCamera();
                                  if (!dialogContext.mounted) return;
                                  if (scanned == null ||
                                      scanned.trim().isEmpty) {
                                    return;
                                  }
                                  await addOrd(
                                    dialogContext: dialogContext,
                                    dialogRef: dialogRef,
                                    setDialogState: setDialogState,
                                    codeOverride: scanned,
                                  );
                                },
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Escanear'),
                        ),
                      ],
                    ),
                    if (processing) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'ORDs relacionadas (no editables)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: relaciones.isEmpty
                          ? const Center(child: Text('Sin ORDs relacionadas.'))
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SingleChildScrollView(
                                child: DataTable(
                                  columns: const [
                                    DataColumn(label: Text('ORD')),
                                    DataColumn(label: Text('Cliente')),
                                    DataColumn(label: Text('Nombre cliente')),
                                    DataColumn(label: Text('Articulo')),
                                    DataColumn(label: Text('Descripcion')),
                                    DataColumn(label: Text('Cantidad')),
                                    DataColumn(label: Text('Acciones')),
                                  ],
                                  rows: relaciones
                                      .map(
                                        (row) => DataRow(
                                          cells: [
                                            DataCell(Text(row.iord)),
                                            DataCell(Text(row.clien)),
                                            DataCell(
                                              SizedBox(
                                                width: 220,
                                                child: Text(row.ncliente),
                                              ),
                                            ),
                                            DataCell(Text(row.art)),
                                            DataCell(
                                              SizedBox(
                                                width: 280,
                                                child: Text(row.descArt),
                                              ),
                                            ),
                                            DataCell(Text(_money(row.ctd))),
                                            DataCell(
                                              IconButton(
                                                tooltip: 'Eliminar ORD',
                                                onPressed: processing
                                                    ? null
                                                    : () {
                                                        dialogRef
                                                            .read(
                                                              ordenesTrabajoIncidenciaRelacionProvider
                                                                  .notifier,
                                                            )
                                                            .state = relaciones
                                                            .where(
                                                              (item) =>
                                                                  item.iord
                                                                      .trim()
                                                                      .toUpperCase() !=
                                                                  row.iord
                                                                      .trim()
                                                                      .toUpperCase(),
                                                            )
                                                            .toList(
                                                              growable: false,
                                                            );
                                                      },
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: processing
                      ? null
                      : () {
                          dialogRef
                                  .read(
                                    ordenesTrabajoIncidenciaRelacionProvider
                                        .notifier,
                                  )
                                  .state =
                              const <OrdenTrabajoEnviarRelacionItem>[];
                          _ordEnviarCtrl.clear();
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: processing
                      ? null
                      : () {
                          _ordEnviarCtrl.clear();
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Cerrar'),
                ),
                ElevatedButton.icon(
                  onPressed: processing || relaciones.isEmpty
                      ? null
                      : () => ejecutarRelacionadas(
                          dialogContext: dialogContext,
                          dialogRef: dialogRef,
                          setDialogState: setDialogState,
                        ),
                  icon: const Icon(Icons.report_problem_outlined),
                  label: const Text('Regresar incidencia'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _doGarantia(
    String iord, {
    String? motivo,
    bool validateCurrentFlow = true,
    bool confirmRequired = true,
  }) async {
    if (validateCurrentFlow) {
      try {
        final detail = await ref
            .read(ordenesTrabajoApiProvider)
            .fetchDetail(iord);
        final flujoCode = _textOf(detail.header['ESTSEGU']);
        if (!_isFlowStatus(flujoCode, 11)) {
          _showError(
            'La ORD $iord debe estar en flujo 11 (ENTREGADA A CLIENTE) para registrar garantia.',
          );
          return;
        }
      } catch (e) {
        _showError(
          apiErrorMessage(
            e,
            fallback: 'No se pudo validar el flujo actual de la ORD',
          ),
        );
        return;
      }
    }
    if (confirmRequired) {
      final confirm = await _confirmCambioEstatus(
        title: 'Confirmar garantia',
        targetStatus: '9.3 (GARANTIA APLICADA)',
        total: 1,
        extraMessage:
            'Se cambiará la ORD $iord a estado 9.3 (GARANTIA APLICADA). ¿Deseas continuar?',
      );
      if (confirm != true) return;
    }

    await _executeAction(
      () => ref.read(ordenesTrabajoApiProvider).garantia(iord, motivo: motivo),
    );
  }

  Future<void> _doCambioMaterial(String iord) async {
    await _showCambioMermaDialog(
      iord: iord,
      mode: _OrdCambioMermaMode.cambioMaterial,
    );
  }

  Future<void> _doMerma(String iord) async {
    await _showCambioMermaDialog(iord: iord, mode: _OrdCambioMermaMode.merma);
  }

  Future<void> _showAplicarMermaCambioDialog(String iord) async {
    final api = ref.read(ordenesTrabajoApiProvider);
    final detail = await api.fetchDetail(iord);
    if (!mounted) return;
    final flujoCode = _textOf(detail.header['ESTSEGU']);
    if (!_isFlowStatus(flujoCode, 9.3)) {
      _showError(
        'La ORD $iord debe estar en flujo 9.3 (GARANTIA APLICADA) para aplicar merma o cambio.',
      );
      return;
    }

    const tipoOptions = <Map<String, Object>>[
      {'id': 1, 'label': '1 - Cambio de articulo'},
      {'id': 2, 'label': '2 - Merma de art y cambio'},
    ];

    final motivosByTipo = <int, List<OrdenTrabajoMotivoMovimientoOption>>{};
    int selectedTipo = 1;
    int? selectedMotr;
    bool loadingMotivos = false;
    String? errorMotivos;

    try {
      final initialMotivos = await api.fetchMotivosMovimiento(
        tipo: selectedTipo,
      );
      final uniqueById = <int, OrdenTrabajoMotivoMovimientoOption>{};
      for (final item in initialMotivos) {
        if (item.id <= 0) continue;
        uniqueById[item.id] = item;
      }
      motivosByTipo[selectedTipo] = uniqueById.values.toList(growable: false);
    } catch (e) {
      errorMotivos = apiErrorMessage(
        e,
        fallback: 'No se pudieron cargar los motivos (MOTR).',
      );
    }

    Future<void> loadMotivosForTipo(
      StateSetter setDialogState,
      int tipo,
    ) async {
      if (motivosByTipo.containsKey(tipo)) return;
      setDialogState(() {
        loadingMotivos = true;
        errorMotivos = null;
        selectedMotr = null;
      });
      try {
        final options = await api.fetchMotivosMovimiento(tipo: tipo);
        final uniqueById = <int, OrdenTrabajoMotivoMovimientoOption>{};
        for (final item in options) {
          if (item.id <= 0) continue;
          uniqueById[item.id] = item;
        }
        motivosByTipo[tipo] = uniqueById.values.toList(growable: false);
      } catch (e) {
        errorMotivos = apiErrorMessage(
          e,
          fallback: 'No se pudieron cargar los motivos (MOTR).',
        );
      } finally {
        setDialogState(() {
          loadingMotivos = false;
        });
      }
    }

    if (!mounted || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final motivos = motivosByTipo[selectedTipo] ?? const [];
            final motrDropdownValue =
                (selectedMotr != null &&
                    motivos.any((item) => item.id == selectedMotr))
                ? selectedMotr
                : null;

            return AlertDialog(
              title: const Text('Aplicar merma o cambio'),
              content: SizedBox(
                width: 520,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: selectedTipo,
                      decoration: const InputDecoration(
                        labelText: 'TIPOM (flujo)',
                        border: OutlineInputBorder(),
                      ),
                      items: tipoOptions
                          .map(
                            (item) => DropdownMenuItem<int>(
                              value: item['id'] as int,
                              child: Text(item['label']! as String),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (value) async {
                        final nextTipo = value ?? 1;
                        setDialogState(() {
                          selectedTipo = nextTipo;
                          selectedMotr = null;
                        });
                        await loadMotivosForTipo(setDialogState, nextTipo);
                      },
                    ),
                    const SizedBox(height: 12),
                    if (loadingMotivos)
                      const Center(child: CircularProgressIndicator())
                    else
                      DropdownButtonFormField<int>(
                        initialValue: motrDropdownValue,
                        decoration: const InputDecoration(
                          labelText: 'MOTR (motivo)',
                          border: OutlineInputBorder(),
                        ),
                        items: motivos
                            .map(
                              (item) => DropdownMenuItem<int>(
                                value: item.id,
                                child: Text(
                                  '${item.id} - ${item.label}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedMotr = value;
                          });
                        },
                      ),
                    if ((errorMotivos ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorMotivos!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: loadingMotivos
                      ? null
                      : () async {
                          final motr = selectedMotr;
                          if (motr == null || motr <= 0) {
                            _showError('Selecciona un MOTR válido.');
                            return;
                          }
                          final targetFlow = selectedTipo == 1 ? '9.1' : '9.2';
                          final targetLabel = selectedTipo == 1
                              ? 'REGRESADO PARA CAMBIO'
                              : 'REGRESADO PARA MERMA';
                          final confirm = await _confirmCambioEstatus(
                            title: 'Confirmar aplicación',
                            targetStatus: '$targetFlow ($targetLabel)',
                            total: 1,
                            extraMessage:
                                'La ORD $iord avanzará al flujo $targetFlow usando TIPOM=$selectedTipo y MOTR=$motr.',
                          );
                          if (confirm != true) return;
                          if (!mounted || !dialogCtx.mounted) return;
                          Navigator.of(dialogCtx).pop();
                          await _executeAction(
                            () => api.aplicarMermaCambio(
                              iord,
                              tipom: selectedTipo,
                              motr: motr,
                            ),
                          );
                          if (!mounted) return;
                          await _showCambioMermaDialog(
                            iord: iord,
                            mode: selectedTipo == 1
                                ? _OrdCambioMermaMode.cambioMaterial
                                : _OrdCambioMermaMode.merma,
                          );
                        },
                  child: const Text('Aplicar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showCambioMermaDialog({
    required String iord,
    required _OrdCambioMermaMode mode,
  }) async {
    final api = ref.read(ordenesTrabajoApiProvider);
    final detail = await api.fetchDetail(iord);
    if (!mounted) return;
    final header = detail.header;
    final isEstadoPanel = widget.panelMode == OrdenesTrabajoPanelMode.estado;

    final flujoCode = _textOf(header['ESTSEGU']);
    final isIncidenciaCambioFlow = _isFlowStatus(flujoCode, 9.1);
    final isIncidenciaMermaFlow = _isFlowStatus(flujoCode, 9.2);
    final isSinFlujo = flujoCode.trim().isEmpty;
    final tipomValue = _parseIntLike(
      _textOf(header['TIPOM'], fallback: _textOf(header['TPOM'])),
    );
    final isCambioMaterialSinFlujo =
        mode == _OrdCambioMermaMode.cambioMaterial && isSinFlujo;
    if (tipomValue != mode.tipom && !isCambioMaterialSinFlujo) {
      _showError(mode.invalidFlowMessage(iord));
      return;
    }
    if (!isEstadoPanel &&
        !_isFlowStatus(flujoCode, mode.requiredFlow) &&
        !isCambioMaterialSinFlujo) {
      _showError(mode.invalidFlowMessage(iord));
      return;
    }

    List<OrdenTrabajoMotivoMovimientoOption> motivoOptions =
        const <OrdenTrabajoMotivoMovimientoOption>[];
    try {
      motivoOptions = await api.fetchMotivosMovimiento(tipo: mode.tipom);
    } catch (_) {
      motivoOptions = const <OrdenTrabajoMotivoMovimientoOption>[];
    }
    final motivoIdsExcluidos = mode == _OrdCambioMermaMode.cambioMaterial
        ? const <int>{1, 2}
        : const <int>{};
    final motivoPorId = <int, OrdenTrabajoMotivoMovimientoOption>{};
    for (final item in motivoOptions) {
      if (item.id <= 0 || motivoIdsExcluidos.contains(item.id)) continue;
      motivoPorId.putIfAbsent(item.id, () => item);
    }
    motivoOptions = motivoPorId.values.toList(growable: false);
    if (!mounted) return;

    late OrdenTrabajoCambioMermaContext cmContext;
    try {
      cmContext = await api.fetchCambioMermaContext(iord, tipo: mode.tipom);
    } catch (e) {
      if (!mounted) return;
      _showError(
        apiErrorMessage(
          e,
          fallback: 'No se pudo cargar el contexto de cambio material/merma.',
        ),
      );
      return;
    }
    if (!mounted) return;

    Map<String, dynamic> original = cmContext.original;
    Map<String, dynamic> draft = cmContext.draft;

    final panel = ref.read(_panelProvider).valueOrNull;
    final laboratoriosPanel =
        panel?.laboratorios ?? const <OrdenTrabajoLaboratorioOption>[];
    final sucOrd = _textOf(original['SUC'], fallback: _textOf(header['SUC']));
    final laborIdForCollaborator = _parseLaboratorioId(
      _textOf(original['LABOR'], fallback: _textOf(draft['LABOR'])),
    );
    final laboratorioParaColaborador = laboratoriosPanel
        .where((item) => item.id == laborIdForCollaborator)
        .firstOrNull;
    final laboratorioDescripcion = [
      laboratorioParaColaborador?.tipoLab ?? '',
      laboratorioParaColaborador?.lab ?? '',
    ].join(' ').trim().toUpperCase();
    final tipoOrdParaColaborador = _textOf(
      original['TIPO'],
      fallback: _textOf(draft['TIPO'], fallback: _textOf(header['TIPO'])),
    ).trim().toUpperCase();
    final deptoColaborador =
        laboratorioDescripcion.contains('BISEL') ||
            (!laboratorioDescripcion.contains('MAQUIL') &&
                tipoOrdParaColaborador.contains('BISEL'))
        ? 'BISELADO'
        : 'TALLER';
    final sucOrdNormalizada = sucOrd.trim().toUpperCase();
    final esMermaCordobaEnVeracruz =
        isIncidenciaMermaFlow &&
        const {'DF04', 'DF14', 'DF24'}.contains(sucOrdNormalizada) &&
        laboratorioDescripcion.contains('MAQUIL') &&
        laboratorioDescripcion.contains('VERACRUZ');
    final sucColaborador =
        laboratorioParaColaborador?.labSuc.trim().isNotEmpty == true
        ? laboratorioParaColaborador!.labSuc.trim()
        : sucOrd;
    final sucColaboradorAdicional = esMermaCordobaEnVeracruz
        ? sucOrdNormalizada
        : null;
    final panelRoleForMerma = (panel?.roleCode ?? '').trim().toUpperCase();
    final canChangeMermaCollaborator =
        mode == _OrdCambioMermaMode.merma &&
        <String>{
          'JEF_TALLER',
          'ANALISTA_ORD',
          'AUX_JEF_TALLER',
          'AUX_JEFE_TALLER',
          'AUXILIAR_JEF_TALLER',
          'AUXILIAR_JEFE_TALLER',
        }.contains(panelRoleForMerma);
    List<OrdenTrabajoColaboradorOption> mermaColaboradores =
        const <OrdenTrabajoColaboradorOption>[];
    List<OrdenTrabajoColaboradorOption> mermaAnalistas =
        const <OrdenTrabajoColaboradorOption>[];
    List<OrdenTrabajoColaboradorOption> mermaCajeros =
        const <OrdenTrabajoColaboradorOption>[];
    String? selectedMermaCajero;
    if (mode == _OrdCambioMermaMode.merma) {
      try {
        mermaCajeros = await api.fetchMermaCajeros();
      } catch (_) {
        mermaCajeros = const <OrdenTrabajoColaboradorOption>[];
      }
    }
    if (canChangeMermaCollaborator) {
      try {
        mermaAnalistas = await api.fetchMermaAnalistaColaboradores();
      } catch (_) {
        mermaAnalistas = const <OrdenTrabajoColaboradorOption>[];
      }
    }
    if (canChangeMermaCollaborator && sucColaborador.isNotEmpty) {
      try {
        final colaboradoresLaboratorio = await api.fetchAsignarColaboradores(
          sucColaborador,
          depto: deptoColaborador,
        );
        final colaboradoresPorId = <String, OrdenTrabajoColaboradorOption>{
          for (final item in colaboradoresLaboratorio) item.idopv: item,
        };
        if (sucColaboradorAdicional != null &&
            sucColaboradorAdicional != sucColaborador) {
          for (final deptoCordoba in const ['TALLER', 'BISELADO']) {
            try {
              final colaboradoresCordoba = await api.fetchAsignarColaboradores(
                sucColaboradorAdicional,
                depto: deptoCordoba,
              );
              for (final item in colaboradoresCordoba) {
                colaboradoresPorId.putIfAbsent(item.idopv, () => item);
              }
            } catch (_) {
              // Conserva las listas cargadas si falla un departamento de Córdoba.
            }
          }
        }
        mermaColaboradores = colaboradoresPorId.values.toList(growable: false);
      } catch (_) {
        mermaColaboradores = const <OrdenTrabajoColaboradorOption>[];
      }
    }
    if (!mounted) return;
    String? selectedMermaCollaborator =
        mermaColaboradores.any(
          (item) => item.idopv == _textOf(original['ASIGN']),
        )
        ? _textOf(original['ASIGN'])
        : null;
    String? selectedMermaAnalista =
        mermaAnalistas.any((item) => item.idopv == _textOf(original['ASIGN']))
        ? _textOf(original['ASIGN'])
        : null;
    final motivoCtrl = TextEditingController();
    bool isAnalistaCapturaIncorrectaMotive(int? motr) =>
        mode == _OrdCambioMermaMode.merma &&
        (motr == 21 ||
            motivoCtrl.text.trim().toUpperCase() ==
                'TRABAJO MAL CAPTURADO POR ANALISTA');
    final tipoOrd = _textOf(draft['TIPO'], fallback: _textOf(header['TIPO']));
    final ctdOriginal = _toNum(original['CTD']) ?? _toNum(header['CTD']) ?? 0;
    final pvtaOriginal = _toNum(original['PVTAT_BASE']) ?? 0;
    final artOriginal = _textOf(
      original['ART'],
      fallback: _textOf(header['ART']),
    );
    final upcOriginal = _textOf(
      original['UPC'],
      fallback: _textOf(header['UPC']),
    );
    final desOriginal = _textOf(
      original['DES'],
      fallback: _textOf(
        original['DESCART'],
        fallback: _textOf(
          header['DESCART'],
          fallback: _textOf(header['DESCRT']),
        ),
      ),
    );

    final draftArt = _textOf(draft['ART'], fallback: artOriginal);
    final draftDes = _textOf(draft['DES']);
    final sameArtAsOriginal =
        draftArt.trim().toUpperCase() == artOriginal.trim().toUpperCase();

    final artNuevoCtrl = TextEditingController(text: draftArt);
    final upcNuevoCtrl = TextEditingController(
      text: _textOf(draft['UPC'], fallback: upcOriginal),
    );
    final desNuevoCtrl = TextEditingController(
      text: draftDes.isNotEmpty
          ? draftDes
          : (sameArtAsOriginal ? desOriginal : ''),
    );
    final docDifCtrl = TextEditingController(text: _textOf(draft['DOCDIF']));

    final initialMotrRaw = _parseIntLike(
      _textOf(original['MOTR'], fallback: _textOf(draft['MOTR'])),
    );
    final initialMotr = (initialMotrRaw != null && initialMotrRaw > 0)
        ? initialMotrRaw
        : null;
    int? selectedMotr = motivoOptions.any((item) => item.id == initialMotr)
        ? initialMotr
        : null;
    bool requiresMermaCashier(int? motivoId) =>
        mode == _OrdCambioMermaMode.merma &&
        motivoOptions.any(
          (item) =>
              item.id == motivoId &&
              item.label.trim().toUpperCase() ==
                  'RECETA MAL REALIZADA POR CAJERO',
        );
    if (selectedMotr != null) {
      final selected = motivoOptions.firstWhere(
        (item) => item.id == selectedMotr,
      );
      motivoCtrl.text = selected.label;
    } else {
      motivoCtrl.text = _textOf(
        draft['MOTIVO'],
        fallback: _textOf(original['MOTR']),
      );
    }

    String selectedLabor = _normalizeLaboratorioValue(_textOf(draft['LABOR']));
    double? normalizeCtdCMValue(num? value) {
      if (value == null) return null;
      final numeric = value.toDouble();
      if ((numeric - 0.5).abs() <= 0.0001) return 0.5;
      if ((numeric - 1).abs() <= 0.0001) return 1;
      return null;
    }

    List<double> allowedCtdCMValues() {
      final originalCtd = _toNum(original['CTD'])?.toDouble();
      if (originalCtd != null && (originalCtd - 0.5).abs() <= 0.0001) {
        return const [0.5];
      }
      return const [1, 0.5];
    }

    final initialCtdCMOptions = allowedCtdCMValues();
    double? selectedCtdCM = normalizeCtdCMValue(_toNum(original['CTD_C_M']));
    if (selectedCtdCM == null || !initialCtdCMOptions.contains(selectedCtdCM)) {
      final originalCtd = normalizeCtdCMValue(_toNum(original['CTD']));
      selectedCtdCM =
          originalCtd != null && initialCtdCMOptions.contains(originalCtd)
          ? originalCtd
          : initialCtdCMOptions.first;
    }
    double? selectedPvtaNuevo =
        _toNum(draft['PVTA'])?.toDouble() ??
        _toNum(original['PVTA_UNITARIO_BASE'])?.toDouble();
    bool processingArticulo = false;
    bool submitting = false;
    bool dirty = false;

    void applyCambioMermaContext(OrdenTrabajoCambioMermaContext updated) {
      cmContext = updated;
      original = cmContext.original;
      draft = cmContext.draft;
      selectedLabor = _normalizeLaboratorioValue(
        _textOf(updated.draft['LABOR']),
      );
      final updatedCtdOptions = allowedCtdCMValues();
      final updatedCtdCM = normalizeCtdCMValue(
        _toNum(updated.original['CTD_C_M']),
      );
      final updatedOriginalCtd = normalizeCtdCMValue(
        _toNum(updated.original['CTD']),
      );
      selectedCtdCM =
          updatedCtdCM != null && updatedCtdOptions.contains(updatedCtdCM)
          ? updatedCtdCM
          : updatedOriginalCtd != null &&
                updatedCtdOptions.contains(updatedOriginalCtd)
          ? updatedOriginalCtd
          : updatedCtdOptions.first;
      selectedPvtaNuevo =
          _toNum(updated.draft['PVTA'])?.toDouble() ??
          _toNum(updated.original['PVTA_UNITARIO_BASE'])?.toDouble();
      artNuevoCtrl.text = _textOf(updated.draft['ART']);
      upcNuevoCtrl.text = _textOf(updated.draft['UPC']);
      desNuevoCtrl.text = _textOf(updated.draft['DES']);
      docDifCtrl.text = _textOf(updated.draft['DOCDIF']);
      final motrFromDraft = _parseIntLike(
        _textOf(
          updated.original['MOTR'],
          fallback: _textOf(updated.draft['MOTR']),
        ),
      );
      selectedMotr =
          (motrFromDraft != null &&
              motrFromDraft > 0 &&
              motivoOptions.any((item) => item.id == motrFromDraft))
          ? motrFromDraft
          : null;
      if (selectedMotr != null) {
        motivoCtrl.text = motivoOptions
            .firstWhere((item) => item.id == selectedMotr)
            .label;
      } else {
        motivoCtrl.text = _textOf(updated.draft['MOTIVO']);
      }
    }

    var refreshPanelAfterDialog = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isEstadoPanel =
              widget.panelMode == OrdenesTrabajoPanelMode.estado;
          final panelRoleCode = (panel?.roleCode ?? '').trim().toUpperCase();
          final isCambioMermaAuthorizationRole =
              _isCambioMermaAuthorizationRole(panelRoleCode);
          final canAuthorizeCambioMerma =
              _isAdmin || isCambioMermaAuthorizationRole;
          final isMermaCashierMotive = requiresMermaCashier(selectedMotr);
          final isMermaAnalistaCapturaIncorrecta =
              isAnalistaCapturaIncorrectaMotive(selectedMotr);
          final laboratoriosByTipo = _laboratoriosDetallePorTipo(
            laboratoriosPanel,
            tipoOrd,
            sucOrd,
            selectedLabor,
          );
          final editableLaboratorios = laboratoriosByTipo.isNotEmpty
              ? laboratoriosByTipo
              : laboratoriosPanel;
          final laborValue =
              editableLaboratorios.any(
                (lab) => lab.id.toString() == selectedLabor,
              )
              ? selectedLabor
              : null;
          final hasStagingRecord = cmContext.hasStagingRecord;
          final nvaIord = _textOf(draft['NVA_IORD']);
          final hasCreatedOrd = cmContext.hasCreatedOrd;
          final hasPreparedCapture =
              hasStagingRecord &&
              cmContext.selCtrlOrd != null &&
              cmContext.selCtrlOrd != 0;
          final canCreateDraftRecord =
              !isEstadoPanel &&
              !isCambioMermaAuthorizationRole &&
              !hasStagingRecord &&
              !submitting;
          final editableCapture =
              !isEstadoPanel &&
              hasPreparedCapture &&
              cmContext.editable &&
              !hasCreatedOrd &&
              !submitting;
          final canEditBaseFields =
              !isEstadoPanel &&
              !isCambioMermaAuthorizationRole &&
              !hasCreatedOrd &&
              !submitting &&
              (cmContext.selCtrlOrd == null ||
                  cmContext.selCtrlOrd == 0 ||
                  cmContext.selCtrlOrd == 13 ||
                  cmContext.selCtrlOrd == 15);
          final canRequestAuthorization =
              !isEstadoPanel &&
              !isCambioMermaAuthorizationRole &&
              hasStagingRecord &&
              !hasCreatedOrd &&
              editableCapture &&
              (cmContext.selCtrlOrd == 13 || cmContext.selCtrlOrd == 15);
          final canAuthorizeCapture =
              !isEstadoPanel &&
              canAuthorizeCambioMerma &&
              hasStagingRecord &&
              !hasCreatedOrd &&
              cmContext.selCtrlOrd == 14 &&
              !submitting;
          final canRetrabajoCapture =
              !isEstadoPanel &&
              canAuthorizeCambioMerma &&
              hasStagingRecord &&
              !hasCreatedOrd &&
              cmContext.selCtrlOrd == 14 &&
              !submitting;
          final canCancelByRole =
              _isAdmin ||
              (mode == _OrdCambioMermaMode.cambioMaterial
                  ? <String>{
                      'JEF_TALLER',
                      'ANALISTA_ORD',
                      'ENC_MAQUILA',
                      'ENC_BISEL',
                    }.contains(panelRoleCode)
                  : <String>{
                      'JEF_TALLER',
                      'ANALISTA_ORD',
                      'ANALISTA',
                      'ENC_MAQUILA',
                      'ENC_BISEL',
                      'AUX_JEF_TALLER',
                      'AUX_JEFE_TALLER',
                      'AUXILIAR_JEF_TALLER',
                      'AUXILIAR_JEFE_TALLER',
                    }.contains(panelRoleCode));
          final canCancelSolicitud =
              !isEstadoPanel &&
              canCancelByRole &&
              !hasCreatedOrd &&
              (mode == _OrdCambioMermaMode.cambioMaterial
                  ? isIncidenciaCambioFlow
                  : isIncidenciaMermaFlow) &&
              !submitting;
          final canPrintFormato =
              hasCreatedOrd && cmContext.canPrintFormato && !submitting;
          final canPrintSaldo =
              hasCreatedOrd && cmContext.canPrintSaldo && !submitting;
          final diferenciaCaptura = cmContext.diferenciaEconomica;
          final ctdCMOptions = allowedCtdCMValues();
          final saldoCapturaLabel = diferenciaCaptura > 0.009
              ? 'SALDO EN CONTRA DEL CLIENTE'
              : diferenciaCaptura < -0.009
              ? 'SALDO A FAVOR DEL CLIENTE'
              : 'SIN DIFERENCIA';
          final selectedMotrValue =
              selectedMotr != null &&
                  motivoOptions.any((item) => item.id == selectedMotr)
              ? selectedMotr
              : null;
          final pvtaCaptura =
              _toNum(draft['PVTA']) ??
              selectedPvtaNuevo ??
              _toNum(original['PVTA_UNITARIO_BASE']) ??
              0;

          Widget roField(String label, String value, {int maxLines = 1}) {
            return TextFormField(
              key: ValueKey('$label::$value::$maxLines'),
              initialValue: value,
              readOnly: true,
              maxLines: maxLines,
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            );
          }

          return AlertDialog(
            title: Text(mode.dialogTitle),
            content: SizedBox(
              width: 1240,
              child: SingleChildScrollView(
                child: Row(
                  textDirection: TextDirection.rtl,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nueva ORD (captura)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (cmContext.message.trim().isNotEmpty)
                            Text(
                              cmContext.message.trim(),
                              style: TextStyle(
                                color: cmContext.blockedByAuthorization
                                    ? Colors.orange.shade800
                                    : AppColors.navyLight,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (hasCreatedOrd)
                            Text(
                              'Nueva ORD ya creada: $nvaIord. CTD_C_M y MOTR bloqueados.',
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (hasCreatedOrd &&
                              (_textOf(original['USR_AUT_CYM']).isNotEmpty ||
                                  _toDate(original['FCN_AUT_CYM']) != null))
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Autorizó: ${_textOf(original['USR_AUT_CYM'], fallback: 'N/D')}  ${_fmtDate(_toDate(original['FCN_AUT_CYM']))}',
                                style: TextStyle(
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (!hasCreatedOrd && nvaIord.isNotEmpty)
                            Text(
                              'NVA_IORD reservada: $nvaIord',
                              style: TextStyle(
                                color: AppColors.navyLight,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (!hasStagingRecord)
                            Text(
                              'Presiona "Crear Nueva ORD" para generar registro temporal.',
                              style: TextStyle(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          const SizedBox(height: 10),
                          if (!hasStagingRecord)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.orange.shade300,
                                ),
                                color: Colors.orange.shade50,
                              ),
                              child: Text(
                                'Sin registro temporal para esta ORD. '
                                'Crea primero la nueva ORD para habilitar la captura y acciones.',
                                style: TextStyle(
                                  color: Colors.orange.shade900,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (hasStagingRecord)
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                SizedBox(
                                  width: 220,
                                  child: roField('NVA_IORD', nvaIord),
                                ),
                                SizedBox(
                                  width: 190,
                                  child: TextField(
                                    controller: artNuevoCtrl,
                                    readOnly: true,
                                    enabled: !submitting,
                                    decoration: const InputDecoration(
                                      labelText: 'ART actual',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 180,
                                  child: TextField(
                                    controller: upcNuevoCtrl,
                                    readOnly: true,
                                    enabled: !submitting,
                                    decoration: const InputDecoration(
                                      labelText: 'UPC',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 320,
                                  child: TextField(
                                    controller: desNuevoCtrl,
                                    readOnly: true,
                                    enabled: !submitting,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'DES',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 130,
                                  child: roField('PVTA', _money(pvtaCaptura)),
                                ),
                                SizedBox(
                                  width: 120,
                                  child: roField(
                                    'Cantidad',
                                    _money(_toNum(draft['CTD']) ?? 0),
                                  ),
                                ),
                                SizedBox(
                                  width: 130,
                                  child: roField(
                                    'Subtotal',
                                    _money(cmContext.subtotalNuevo),
                                  ),
                                ),
                                SizedBox(
                                  width: 120,
                                  child: roField(
                                    'IVA',
                                    _money(cmContext.ivaNuevo),
                                  ),
                                ),
                                SizedBox(
                                  width: 130,
                                  child: roField(
                                    'Total',
                                    _money(cmContext.totalNuevo),
                                  ),
                                ),
                                SizedBox(
                                  width: 150,
                                  child: roField(
                                    'Diferencia',
                                    _money(diferenciaCaptura),
                                  ),
                                ),
                                SizedBox(
                                  width: 260,
                                  child: roField(
                                    'Saldo',
                                    saldoCapturaLabel,
                                    maxLines: 2,
                                  ),
                                ),
                                SizedBox(
                                  width: 170,
                                  child: roField(
                                    'Origen precio',
                                    cmContext.newPriceSource,
                                  ),
                                ),
                                SizedBox(
                                  width: 140,
                                  child: roField(
                                    'TIPO',
                                    _textOf(draft['TIPO'], fallback: tipoOrd),
                                  ),
                                ),
                                SizedBox(
                                  width: 230,
                                  child: editableLaboratorios.isEmpty
                                      ? roField('LAB', selectedLabor)
                                      : DropdownButtonFormField<String>(
                                          initialValue: laborValue,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'LAB',
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                          items: editableLaboratorios
                                              .map(
                                                (lab) =>
                                                    DropdownMenuItem<String>(
                                                      value: lab.id.toString(),
                                                      child: Text(
                                                        lab.lab.trim().isEmpty
                                                            ? lab.id.toString()
                                                            : lab.lab.trim(),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                              )
                                              .toList(growable: false),
                                          onChanged: editableCapture
                                              ? (value) => setDialogState(() {
                                                  selectedLabor = value ?? '';
                                                  dirty = true;
                                                })
                                              : null,
                                        ),
                                ),
                              ],
                            ),
                          if (hasStagingRecord &&
                              cmContext.priceDifferenceMessage
                                  .trim()
                                  .isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                cmContext.priceDifferenceMessage.trim(),
                                style: TextStyle(
                                  color: Colors.orange.shade900,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (hasStagingRecord) const SizedBox(height: 10),
                          if (hasStagingRecord)
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed:
                                      !editableCapture ||
                                          processingArticulo ||
                                          submitting
                                      ? null
                                      : () async {
                                          setDialogState(
                                            () => processingArticulo = true,
                                          );
                                          try {
                                            final picked =
                                                await _showBuscarArticuloCambioMermaDialog(
                                                  suc: sucOrd,
                                                  tipoHint: tipoOrd,
                                                );
                                            if (!ctx.mounted ||
                                                picked == null) {
                                              return;
                                            }
                                            final updated = await api
                                                .actualizarArticuloCambioMerma(
                                                  iord,
                                                  tipo: mode.tipom,
                                                  artNuevo: picked.art,
                                                  pvtaNuevo: picked.pvta
                                                      ?.toDouble(),
                                                );
                                            if (!ctx.mounted || !mounted) {
                                              return;
                                            }
                                            setDialogState(() {
                                              applyCambioMermaContext(updated);
                                              dirty = false;
                                            });
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  updated.message.isEmpty
                                                      ? 'Artículo actualizado en captura temporal.'
                                                      : updated.message,
                                                ),
                                              ),
                                            );
                                          } catch (e) {
                                            if (!ctx.mounted || !mounted) {
                                              return;
                                            }
                                            _showError(
                                              apiErrorMessage(
                                                e,
                                                fallback:
                                                    'No se pudo actualizar el artículo en la captura.',
                                              ),
                                            );
                                          } finally {
                                            if (ctx.mounted) {
                                              setDialogState(
                                                () =>
                                                    processingArticulo = false,
                                              );
                                            }
                                          }
                                        },
                                  icon: const Icon(Icons.search),
                                  label: const Text(
                                    'Buscar Articulo para cambiar',
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Resumen ORD original',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Colors.deepPurple.shade700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (canChangeMermaCollaborator &&
                              !isMermaCashierMotive &&
                              !isMermaAnalistaCapturaIncorrecta &&
                              mermaColaboradores.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: SizedBox(
                                width: 518,
                                child: DropdownButtonFormField<String>(
                                  initialValue:
                                      mermaColaboradores.any(
                                        (item) =>
                                            item.idopv ==
                                            selectedMermaCollaborator,
                                      )
                                      ? selectedMermaCollaborator
                                      : null,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Cambio de colaborador responsable',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  hint: const Text('Seleccionar colaborador'),
                                  items: mermaColaboradores
                                      .map(
                                        (item) => DropdownMenuItem<String>(
                                          value: item.idopv,
                                          child: Text(
                                            item.depto.trim().isEmpty
                                                ? '${item.sucNombre.trim().isEmpty ? item.suc : item.sucNombre} — ${item.label}'
                                                : '${item.sucNombre.trim().isEmpty ? item.suc : item.sucNombre} — ${item.label} — ${item.depto}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(growable: false),
                                  onChanged: editableCapture
                                      ? (value) => setDialogState(() {
                                          selectedMermaCollaborator = value;
                                          dirty = true;
                                        })
                                      : null,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  width: 130,
                                  child: roField(
                                    'Orden',
                                    _textOf(
                                      original['IORD'],
                                      fallback: _textOf(header['IORD']),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 185,
                                  child: roField(
                                    'IDFOL',
                                    _textOf(
                                      original['IDFOL'],
                                      fallback: _textOf(header['IDFOL']),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 125,
                                  child: roField(
                                    'Fecha creación',
                                    _fmtDate(_toDate(original['FCNS'])),
                                  ),
                                ),
                                SizedBox(
                                  width: 125,
                                  child: roField(
                                    'Fecha entrega',
                                    _fmtDate(
                                      _toDate(
                                        original['FCNM'] ??
                                            original['FCNMOD'] ??
                                            original['FCNS'],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  width: 518,
                                  child: roField(
                                    'Cliente',
                                    _textOf(
                                      original['NCLIENTE'],
                                      fallback: _textOf(original['CLIEN']),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  width: 180,
                                  child: roField('Artículo', artOriginal),
                                ),
                                SizedBox(
                                  width: 330,
                                  child: roField(
                                    'Descripción',
                                    desOriginal,
                                    maxLines: 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  width: 100,
                                  child: roField(
                                    'Cantidad',
                                    _money(ctdOriginal),
                                  ),
                                ),
                                SizedBox(
                                  width: 100,
                                  child: roField(
                                    'PVTAT base',
                                    _money(pvtaOriginal),
                                  ),
                                ),
                                SizedBox(
                                  width: 100,
                                  child: roField(
                                    'Subtotal',
                                    _money(cmContext.subtotalOriginal),
                                  ),
                                ),
                                SizedBox(
                                  width: 100,
                                  child: roField(
                                    'IVA',
                                    _money(cmContext.ivaOriginal),
                                  ),
                                ),
                                SizedBox(
                                  width: 100,
                                  child: roField(
                                    'Total',
                                    _money(cmContext.totalOriginal),
                                  ),
                                ),
                                SizedBox(
                                  width: 160,
                                  child: roField(
                                    'Origen precio',
                                    cmContext.originalPriceSource,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (cmContext.originalPriceWarning.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                cmContext.originalPriceWarning.trim(),
                                style: TextStyle(
                                  color: Colors.orange.shade900,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          roField(
                            'Comentarios',
                            _textOf(
                              original['COMAD'],
                              fallback: _textOf(header['COMAD']),
                            ),
                            maxLines: 2,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  width: 320,
                                  child: roField(
                                    'Estatus flujo',
                                    _flowDescripcion(
                                      _textOf(
                                        original['ESTSEGU'],
                                        fallback: _textOf(header['ESTSEGU']),
                                      ),
                                      _textOf(
                                        original['ESTSEGU_DESC'],
                                        fallback: _textOf(
                                          original['DESCFLUJO'],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 190,
                                  child: roField(
                                    'selCtrlOrd / DESAUTO',
                                    [
                                          _textOf(cmContext.selCtrlOrd),
                                          _textOf(original['DESAUTO']),
                                        ]
                                        .where((item) => item.trim().isNotEmpty)
                                        .join(' - '),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: SizedBox(
                              width: 250,
                              child: DropdownButtonFormField<double>(
                                initialValue: selectedCtdCM,
                                isExpanded: true,
                                hint: const Text('Seleccionar'),
                                decoration: const InputDecoration(
                                  labelText: 'CTD_C_M',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: ctdCMOptions
                                    .map(
                                      (value) => DropdownMenuItem<double>(
                                        value: value,
                                        child: Text(value == 1 ? '1' : '0.5'),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: canEditBaseFields
                                    ? (value) => setDialogState(() {
                                        selectedCtdCM = value;
                                        dirty = true;
                                      })
                                    : null,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: SizedBox(
                              width: 510,
                              child: motivoOptions.isEmpty
                                  ? TextField(
                                      controller: motivoCtrl,
                                      enabled: canEditBaseFields,
                                      maxLines: 2,
                                      decoration: const InputDecoration(
                                        labelText: 'MOTR (motivo)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      onChanged: (_) => setDialogState(() {
                                        dirty = true;
                                        if (isAnalistaCapturaIncorrectaMotive(
                                              selectedMotr,
                                            ) &&
                                            !mermaAnalistas.any(
                                              (item) =>
                                                  item.idopv ==
                                                  selectedMermaAnalista,
                                            )) {
                                          selectedMermaAnalista = null;
                                        }
                                      }),
                                    )
                                  : DropdownButtonFormField<int>(
                                      initialValue: selectedMotrValue,
                                      isExpanded: true,
                                      hint: const Text('Seleccionar'),
                                      decoration: const InputDecoration(
                                        labelText: 'MOTR (motivo)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      items: motivoOptions
                                          .map(
                                            (item) => DropdownMenuItem<int>(
                                              value: item.id,
                                              child: Text(
                                                '${item.id} - ${item.label}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(growable: false),
                                      onChanged: canEditBaseFields
                                          ? (value) {
                                              setDialogState(() {
                                                selectedMotr = value;
                                                final selected = value == null
                                                    ? null
                                                    : motivoOptions.firstWhere(
                                                        (item) =>
                                                            item.id == value,
                                                      );
                                                motivoCtrl.text =
                                                    selected?.label ?? '';
                                                if (!requiresMermaCashier(
                                                  value,
                                                )) {
                                                  selectedMermaCajero = null;
                                                }
                                                if (isAnalistaCapturaIncorrectaMotive(
                                                      value,
                                                    ) &&
                                                    !mermaAnalistas.any(
                                                      (item) =>
                                                          item.idopv ==
                                                          selectedMermaAnalista,
                                                    )) {
                                                  selectedMermaAnalista = null;
                                                }
                                                dirty = true;
                                              });
                                            }
                                          : null,
                                    ),
                            ),
                          ),
                          if (canChangeMermaCollaborator &&
                              isMermaAnalistaCapturaIncorrecta &&
                              mermaAnalistas.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: SizedBox(
                                width: 510,
                                child: DropdownButtonFormField<String>(
                                  key: ValueKey('merma-analista-$iord'),
                                  initialValue:
                                      mermaAnalistas.any(
                                        (item) =>
                                            item.idopv == selectedMermaAnalista,
                                      )
                                      ? selectedMermaAnalista
                                      : null,
                                  isExpanded: true,
                                  hint: const Text('Seleccionar colaborador'),
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Colaborador responsable de captura',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: mermaAnalistas
                                      .map(
                                        (item) => DropdownMenuItem<String>(
                                          value: item.idopv,
                                          child: Text(
                                            '${item.sucNombre.trim().isEmpty ? item.suc : item.sucNombre} — ${item.label} — ${item.depto}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(growable: false),
                                  onChanged: canEditBaseFields
                                      ? (value) => setDialogState(() {
                                          selectedMermaAnalista = value;
                                          dirty = true;
                                        })
                                      : null,
                                ),
                              ),
                            ),
                          if (canChangeMermaCollaborator &&
                              isMermaAnalistaCapturaIncorrecta &&
                              mermaAnalistas.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'No hay colaboradores permitidos activos para este motivo.',
                              ),
                            ),
                          if (isMermaCashierMotive)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: SizedBox(
                                width: 510,
                                child: DropdownButtonFormField<String>(
                                  initialValue:
                                      mermaCajeros.any(
                                        (item) =>
                                            item.idopv == selectedMermaCajero,
                                      )
                                      ? selectedMermaCajero
                                      : null,
                                  isExpanded: true,
                                  hint: const Text('Seleccionar cajero'),
                                  decoration: const InputDecoration(
                                    labelText: 'Cajero responsable',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: mermaCajeros
                                      .map(
                                        (item) => DropdownMenuItem<String>(
                                          value: item.idopv,
                                          child: Text(
                                            '${item.sucNombre.trim().isEmpty ? item.suc : item.sucNombre} — ${item.label}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(growable: false),
                                  onChanged: canEditBaseFields
                                      ? (value) => setDialogState(() {
                                          selectedMermaCajero = value;
                                          dirty = true;
                                        })
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              if (!hasStagingRecord)
                OutlinedButton.icon(
                  onPressed: canCreateDraftRecord
                      ? () async {
                          final ctdCMValue = selectedCtdCM;
                          final motivoTexto = motivoCtrl.text.trim();
                          if (ctdCMValue == null) {
                            _showError('Selecciona CTD_C_M para continuar.');
                            return;
                          }
                          if (motivoOptions.isNotEmpty &&
                              selectedMotr == null) {
                            _showError(
                              'Selecciona un motivo válido para continuar.',
                            );
                            return;
                          }
                          if (motivoTexto.length < 3) {
                            _showError(
                              'Selecciona o captura un motivo válido.',
                            );
                            return;
                          }
                          setDialogState(() => submitting = true);
                          try {
                            final updated = await api.prepararCambioMerma(
                              iord,
                              tipo: mode.tipom,
                              ctdCM: ctdCMValue,
                              motivo: motivoTexto,
                              motr: selectedMotr,
                            );
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() {
                              applyCambioMermaContext(updated);
                              dirty = false;
                              submitting = false;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  updated.message.isEmpty
                                      ? 'Registro temporal creado para nueva ORD.'
                                      : updated.message,
                                ),
                              ),
                            );
                          } catch (e) {
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() => submitting = false);
                            _showError(
                              apiErrorMessage(
                                e,
                                fallback: 'No se pudo preparar la captura.',
                              ),
                            );
                          }
                        }
                      : null,
                  icon: const Icon(Icons.add_box_outlined),
                  label: const Text('Crear Nueva ORD'),
                ),
              if (hasStagingRecord && !isCambioMermaAuthorizationRole)
                OutlinedButton(
                  onPressed: canRequestAuthorization
                      ? () async {
                          final motivoTexto = motivoCtrl.text.trim();
                          final ctdCMValue = selectedCtdCM;
                          if (isMermaCashierMotive &&
                              (selectedMermaCajero == null ||
                                  selectedMermaCajero!.trim().isEmpty)) {
                            _showError('Selecciona el cajero responsable.');
                            return;
                          }
                          if (isMermaAnalistaCapturaIncorrecta &&
                              !mermaAnalistas.any(
                                (item) => item.idopv == selectedMermaAnalista,
                              )) {
                            _showError(
                              'Para este motivo selecciona un colaborador de la lista permitida.',
                            );
                            return;
                          }
                          if (motivoOptions.isNotEmpty &&
                              selectedMotr == null) {
                            _showError(
                              'Selecciona un motivo válido para continuar.',
                            );
                            return;
                          }
                          if (motivoTexto.length < 3) {
                            _showError(
                              'Selecciona o captura un motivo válido.',
                            );
                            return;
                          }
                          if (ctdCMValue == null) {
                            _showError('Selecciona CTD_C_M para continuar.');
                            return;
                          }
                          if (!ctdCMOptions.contains(ctdCMValue)) {
                            _showError(
                              ctdCMOptions.length == 1
                                  ? 'CTD_C_M solo permite 0.5 cuando la ORD original fue creada por 0.5.'
                                  : 'CTD_C_M solo permite 1 o 0.5 cuando la ORD original fue creada por 1.',
                            );
                            return;
                          }
                          final artNuevo = artNuevoCtrl.text.trim();
                          if (mode == _OrdCambioMermaMode.cambioMaterial) {
                            if (artNuevo.isEmpty) {
                              _showError(
                                'Debes seleccionar un artículo nuevo para cambio material.',
                              );
                              return;
                            }
                          }
                          if (mode == _OrdCambioMermaMode.merma) {
                            final stockArt = artNuevo.isEmpty
                                ? artOriginal
                                : artNuevo;
                            double? stock;
                            try {
                              final stockRows = await ref
                                  .read(datArtApiProvider)
                                  .fetchArticulos(
                                    suc: sucOrd,
                                    sucExact: true,
                                    art: stockArt,
                                    limit: 1,
                                    view: 'lite',
                                  );
                              for (final item in stockRows) {
                                if (item.art.trim().toUpperCase() ==
                                    stockArt.trim().toUpperCase()) {
                                  stock = item.stock;
                                  break;
                                }
                              }
                            } catch (_) {
                              stock = null;
                            }
                            if (!ctx.mounted) return;
                            final hasStock = stock != null && stock > 0;
                            final stockConfirm = await showDialog<bool>(
                              context: ctx,
                              builder: (stockCtx) => AlertDialog(
                                title: Text(
                                  hasStock
                                      ? 'Confirmar existencia'
                                      : 'Verificar con Inventarios',
                                ),
                                content: Text(
                                  hasStock
                                      ? 'El artículo $stockArt tiene existencia en $sucOrd. ¿Deseas continuar con la solicitud?'
                                      : 'No se encontró existencia disponible para el artículo $stockArt en $sucOrd. Verifica con Inventarios antes de continuar. ¿Deseas enviar la solicitud de todos modos?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(stockCtx).pop(false),
                                    child: const Text('Cancelar'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(stockCtx).pop(true),
                                    child: const Text('Continuar'),
                                  ),
                                ],
                              ),
                            );
                            if (stockConfirm != true || !ctx.mounted) return;
                          }
                          final confirm = await _confirmCambioEstatus(
                            title: 'Solicitar autorización',
                            targetStatus: 'selCtrlOrd=14',
                            total: 1,
                            extraMessage: [
                              'IORD origen: $iord',
                              'CTD_C_M: ${_money(ctdCMValue)}',
                              'Motivo: $motivoTexto',
                            ].join('\n'),
                          );
                          if (confirm != true || !ctx.mounted) return;
                          final pvtaNuevoValue =
                              selectedPvtaNuevo ??
                              _toNum(draft['PVTA'])?.toDouble() ??
                              _toNum(
                                original['PVTA_UNITARIO_BASE'],
                              )?.toDouble();
                          setDialogState(() => submitting = true);
                          try {
                            final updated = await api
                                .solicitarAutorizacionCambioMerma(
                                  iord,
                                  tipo: mode.tipom,
                                  ctdCM: ctdCMValue,
                                  pvtaNuevo: pvtaNuevoValue,
                                  artNuevo: artNuevo,
                                  motivo: motivoTexto,
                                  motr: selectedMotr,
                                  labor: _parseLaboratorioId(selectedLabor),
                                  asign: isMermaCashierMotive
                                      ? selectedMermaCajero
                                      : isMermaAnalistaCapturaIncorrecta
                                      ? selectedMermaAnalista
                                      : selectedMermaCollaborator,
                                  cajero: isMermaCashierMotive
                                      ? selectedMermaCajero
                                      : null,
                                  docDif: docDifCtrl.text.trim(),
                                  crearNuevaOrd: true,
                                );
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() {
                              applyCambioMermaContext(updated);
                              dirty = false;
                              submitting = false;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  updated.message.isEmpty
                                      ? 'Autorización solicitada.'
                                      : updated.message,
                                ),
                              ),
                            );
                            refreshPanelAfterDialog = true;
                          } catch (e) {
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() => submitting = false);
                            _showError(
                              apiErrorMessage(
                                e,
                                fallback: 'No se pudo solicitar autorización.',
                              ),
                            );
                          }
                        }
                      : null,
                  child: const Text('Solicitar autorización'),
                ),
              if (hasStagingRecord && canAuthorizeCambioMerma)
                OutlinedButton.icon(
                  onPressed: canRetrabajoCapture
                      ? () async {
                          final confirm = await _confirmCambioEstatus(
                            title: 'Enviar a retrabajo',
                            targetStatus: 'selCtrlOrd=15',
                            total: 1,
                            extraMessage:
                                'La captura volverá a edición para que el usuario operativo la corrija.',
                          );
                          if (confirm != true || !ctx.mounted) return;
                          setDialogState(() => submitting = true);
                          try {
                            final updated = await api.retrabajoCambioMerma(
                              iord,
                              tipo: mode.tipom,
                            );
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() {
                              applyCambioMermaContext(updated);
                              dirty = false;
                              submitting = false;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  updated.message.isEmpty
                                      ? 'Captura enviada a retrabajo.'
                                      : updated.message,
                                ),
                              ),
                            );
                            refreshPanelAfterDialog = true;
                          } catch (e) {
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() => submitting = false);
                            _showError(
                              apiErrorMessage(
                                e,
                                fallback:
                                    'No se pudo devolver la captura a retrabajo.',
                              ),
                            );
                          }
                        }
                      : null,
                  icon: const Icon(Icons.undo_outlined),
                  label: const Text('Regresar para correccion'),
                ),
              if (hasCreatedOrd)
                OutlinedButton.icon(
                  onPressed: canPrintFormato
                      ? () => _printCambioMermaFormato(
                          mode: mode,
                          contextData: cmContext,
                        )
                      : null,
                  icon: const Icon(Icons.print_outlined),
                  label: Text(
                    mode == _OrdCambioMermaMode.cambioMaterial
                        ? 'Imprimir formato cambio'
                        : 'Imprimir formato merma',
                  ),
                ),
              if (hasCreatedOrd)
                OutlinedButton.icon(
                  onPressed: canPrintSaldo
                      ? () => _printCambioMermaSaldo(
                          mode: mode,
                          contextData: cmContext,
                        )
                      : null,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Imprimir saldo'),
                ),
              if (hasStagingRecord && canAuthorizeCambioMerma)
                OutlinedButton.icon(
                  onPressed: canAuthorizeCapture
                      ? () async {
                          final confirm = await _confirmCambioEstatus(
                            title: 'Autorizar',
                            targetStatus:
                                mode == _OrdCambioMermaMode.cambioMaterial
                                ? 'Nueva ORD autorizada y remanente en la ORD original'
                                : 'Crear ORD derivada y remanente si aplica',
                            total: 1,
                            extraMessage:
                                mode == _OrdCambioMermaMode.cambioMaterial
                                ? [
                                    'IORD origen: $iord',
                                    'NVA_IORD reservada: ${nvaIord.isEmpty ? 'Se validará al autorizar' : nvaIord}',
                                    'La nueva ORD queda en flujo 3 con el material cambiado. Si el cambio es parcial, la ORD original conserva el material anterior, la cantidad restante y también queda en flujo 3; si es total, la original se anula.',
                                  ].join('\n')
                                : [
                                    'IORD origen: $iord',
                                    'NVA_IORD reservada: ${nvaIord.isEmpty ? 'Se validará al autorizar' : nvaIord}',
                                    'La autorización registrará MB51; la cantidad no afectada quedará en una ORD activa y la original permanecerá como historial.',
                                  ].join('\n'),
                          );
                          if (confirm != true || !ctx.mounted) return;
                          setDialogState(() => submitting = true);
                          try {
                            final updated = await api.autorizarCambioMerma(
                              iord,
                              tipo: mode.tipom,
                            );
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() {
                              applyCambioMermaContext(updated);
                              dirty = false;
                              submitting = false;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  updated.message.isEmpty
                                      ? 'Cambio/merma autorizado y ORD final creada.'
                                      : updated.message,
                                ),
                              ),
                            );
                            refreshPanelAfterDialog = true;
                          } catch (e) {
                            if (!ctx.mounted || !mounted) return;
                            setDialogState(() => submitting = false);
                            final message = apiErrorMessage(
                              e,
                              fallback: 'No se pudo autorizar la nueva ORD.',
                            );
                            _showError(
                              message == 'Internal server error'
                                  ? 'No se pudo asentar la autorización de cambio/merma.'
                                  : message,
                            );
                          }
                        }
                      : null,
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Autorizar'),
                ),
              if (canCancelSolicitud)
                OutlinedButton.icon(
                  onPressed: () async {
                    final motivoCtrl = TextEditingController();
                    String? motivoError;
                    final motivoCancelacion = await showDialog<String>(
                      context: ctx,
                      builder: (motivoCtx) => StatefulBuilder(
                        builder: (motivoCtx, setMotivoState) => AlertDialog(
                          title: const Text('Cancelar solicitud'),
                          content: SizedBox(
                            width: 460,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'La ORD regresará al colaborador asignado. La captura temporal de cambio/merma se eliminará.',
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: motivoCtrl,
                                  maxLength: 255,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: InputDecoration(
                                    labelText: 'Motivo de cancelación',
                                    border: const OutlineInputBorder(),
                                    errorText: motivoError,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(motivoCtx).pop(),
                              child: const Text('Volver'),
                            ),
                            FilledButton.icon(
                              onPressed: () {
                                final value = motivoCtrl.text.trim();
                                if (value.length < 3) {
                                  setMotivoState(
                                    () => motivoError =
                                        'Captura al menos 3 caracteres.',
                                  );
                                  return;
                                }
                                Navigator.of(motivoCtx).pop(value);
                              },
                              icon: const Icon(Icons.undo_outlined),
                              label: const Text('Continuar'),
                            ),
                          ],
                        ),
                      ),
                    );
                    motivoCtrl.dispose();
                    if (motivoCancelacion == null || !ctx.mounted) return;
                    final confirm = await _confirmCambioEstatus(
                      title: 'Confirmar cancelación',
                      targetStatus: '8 (ASIGNADA AL COLABORADOR)',
                      total: 1,
                      extraMessage: [
                        'IORD: $iord',
                        'Motivo: $motivoCancelacion',
                        'Se conservarán el colaborador y laboratorio asignados.',
                      ].join('\n'),
                    );
                    if (confirm != true || !ctx.mounted) return;
                    setDialogState(() => submitting = true);
                    try {
                      final result = await api.cancelarCambioMerma(
                        iord,
                        tipo: mode.tipom,
                        motivoCancelacion: motivoCancelacion,
                      );
                      if (!ctx.mounted || !mounted) return;
                      refreshPanelAfterDialog = true;
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            result.message.isEmpty
                                ? 'Solicitud cancelada. La ORD regresó al colaborador asignado.'
                                : result.message,
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!ctx.mounted || !mounted) return;
                      setDialogState(() => submitting = false);
                      _showError(
                        apiErrorMessage(
                          e,
                          fallback: 'No se pudo cancelar la solicitud.',
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancelar solicitud'),
                ),
              TextButton(
                onPressed: () async {
                  if (dirty) {
                    final confirmClose = await showDialog<bool>(
                      context: context,
                      builder: (dialogCtx) => AlertDialog(
                        title: const Text('Cerrar captura'),
                        content: const Text(
                          'Hay cambios sin solicitar autorización. ¿Cerrar de todas formas?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(dialogCtx).pop(false),
                            child: const Text('Continuar editando'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.of(dialogCtx).pop(true),
                            child: const Text('Cerrar'),
                          ),
                        ],
                      ),
                    );
                    if (confirmClose != true || !ctx.mounted) return;
                  }
                  Navigator.of(ctx).pop();
                },
                child: const Text('Cerrar'),
              ),
            ],
          );
        },
      ),
    );

    artNuevoCtrl.dispose();
    upcNuevoCtrl.dispose();
    desNuevoCtrl.dispose();
    motivoCtrl.dispose();
    docDifCtrl.dispose();
    if (refreshPanelAfterDialog && mounted) await _reload();
  }

  Future<DatArtModel?> _showBuscarArticuloCambioMermaDialog({
    required String suc,
    String? tipoHint,
  }) async {
    final searchCtrl = TextEditingController();
    final searchFocus = FocusNode();
    final sphCtrl = TextEditingController();
    final cylCtrl = TextEditingController();
    final adicCtrl = TextEditingController();
    final datArtApi = ref.read(datArtApiProvider);
    final jrqApi = JrqApi(ref.read(dioProvider));

    var searchBy = 'DES';
    var loadingResults = false;
    var loadingFilters = false;
    var initialized = false;
    String? errorText;
    String? filterError;
    var hasAppliedSearch = false;
    List<DatArtModel> items = const <DatArtModel>[];
    List<JrqDepaModel> depaItems = const <JrqDepaModel>[];
    List<JrqSubdModel> subdItems = const <JrqSubdModel>[];
    List<JrqClasModel> clasItems = const <JrqClasModel>[];
    List<JrqSclaModel> sclaItems = const <JrqSclaModel>[];
    List<JrqScla2Model> scla2Items = const <JrqScla2Model>[];
    double? selectedDepa;
    double? selectedSubd;
    double? selectedClas;
    double? selectedScla;
    double? selectedScla2;

    double? parseFilterNumber(String value) {
      final normalized = value.trim().replaceAll(',', '.');
      if (normalized.isEmpty) return null;
      return double.tryParse(normalized);
    }

    bool hasCriteria() {
      return searchCtrl.text.trim().isNotEmpty ||
          selectedDepa != null ||
          selectedSubd != null ||
          selectedClas != null ||
          selectedScla != null ||
          selectedScla2 != null ||
          parseFilterNumber(sphCtrl.text) != null ||
          parseFilterNumber(cylCtrl.text) != null ||
          parseFilterNumber(adicCtrl.text) != null;
    }

    Future<void> loadDepa(StateSetter setDialogState) async {
      setDialogState(() {
        loadingFilters = true;
        filterError = null;
      });
      try {
        final found = await jrqApi.fetchDepa();
        if (!mounted) return;
        setDialogState(() => depaItems = found);
      } catch (e) {
        if (!mounted) return;
        setDialogState(
          () => filterError = apiErrorMessage(
            e,
            fallback: 'No se pudieron cargar los filtros de artículos.',
          ),
        );
      } finally {
        if (mounted) {
          setDialogState(() => loadingFilters = false);
        }
      }
    }

    Future<void> loadSubd(StateSetter setDialogState, double? depa) async {
      if (depa == null) {
        setDialogState(() {
          subdItems = const <JrqSubdModel>[];
          clasItems = const <JrqClasModel>[];
          sclaItems = const <JrqSclaModel>[];
          scla2Items = const <JrqScla2Model>[];
          selectedSubd = null;
          selectedClas = null;
          selectedScla = null;
          selectedScla2 = null;
        });
        return;
      }
      setDialogState(() {
        loadingFilters = true;
        filterError = null;
        selectedSubd = null;
        selectedClas = null;
        selectedScla = null;
        selectedScla2 = null;
        subdItems = const <JrqSubdModel>[];
        clasItems = const <JrqClasModel>[];
        sclaItems = const <JrqSclaModel>[];
        scla2Items = const <JrqScla2Model>[];
      });
      try {
        final found = await jrqApi.fetchSubd(depa: depa);
        if (!mounted) return;
        setDialogState(() => subdItems = found);
      } catch (e) {
        if (!mounted) return;
        setDialogState(
          () => filterError = apiErrorMessage(
            e,
            fallback: 'No se pudo cargar SDEP.',
          ),
        );
      } finally {
        if (mounted) {
          setDialogState(() => loadingFilters = false);
        }
      }
    }

    Future<void> loadClas(StateSetter setDialogState, double? subd) async {
      if (subd == null) {
        setDialogState(() {
          clasItems = const <JrqClasModel>[];
          sclaItems = const <JrqSclaModel>[];
          scla2Items = const <JrqScla2Model>[];
          selectedClas = null;
          selectedScla = null;
          selectedScla2 = null;
        });
        return;
      }
      setDialogState(() {
        loadingFilters = true;
        filterError = null;
        selectedClas = null;
        selectedScla = null;
        selectedScla2 = null;
        clasItems = const <JrqClasModel>[];
        sclaItems = const <JrqSclaModel>[];
        scla2Items = const <JrqScla2Model>[];
      });
      try {
        final found = await jrqApi.fetchClas(subd: subd);
        if (!mounted) return;
        setDialogState(() => clasItems = found);
      } catch (e) {
        if (!mounted) return;
        setDialogState(
          () => filterError = apiErrorMessage(
            e,
            fallback: 'No se pudo cargar CLS.',
          ),
        );
      } finally {
        if (mounted) {
          setDialogState(() => loadingFilters = false);
        }
      }
    }

    Future<void> loadScla(StateSetter setDialogState, double? clas) async {
      if (clas == null) {
        setDialogState(() {
          sclaItems = const <JrqSclaModel>[];
          scla2Items = const <JrqScla2Model>[];
          selectedScla = null;
          selectedScla2 = null;
        });
        return;
      }
      setDialogState(() {
        loadingFilters = true;
        filterError = null;
        selectedScla = null;
        selectedScla2 = null;
        sclaItems = const <JrqSclaModel>[];
        scla2Items = const <JrqScla2Model>[];
      });
      try {
        final found = await jrqApi.fetchScla(clas: clas);
        if (!mounted) return;
        setDialogState(() => sclaItems = found);
      } catch (e) {
        if (!mounted) return;
        setDialogState(
          () => filterError = apiErrorMessage(
            e,
            fallback: 'No se pudo cargar SCLS.',
          ),
        );
      } finally {
        if (mounted) {
          setDialogState(() => loadingFilters = false);
        }
      }
    }

    Future<void> loadScla2(StateSetter setDialogState, double? scla) async {
      if (scla == null) {
        setDialogState(() {
          scla2Items = const <JrqScla2Model>[];
          selectedScla2 = null;
        });
        return;
      }
      setDialogState(() {
        loadingFilters = true;
        filterError = null;
        selectedScla2 = null;
        scla2Items = const <JrqScla2Model>[];
      });
      try {
        final found = await jrqApi.fetchScla2(scla: scla);
        if (!mounted) return;
        setDialogState(() => scla2Items = found);
      } catch (e) {
        if (!mounted) return;
        setDialogState(
          () => filterError = apiErrorMessage(
            e,
            fallback: 'No se pudo cargar SCLS2.',
          ),
        );
      } finally {
        if (mounted) {
          setDialogState(() => loadingFilters = false);
        }
      }
    }

    Future<void> clearSearch(StateSetter setDialogState) async {
      setDialogState(() {
        searchBy = 'DES';
        searchCtrl.clear();
        sphCtrl.clear();
        cylCtrl.clear();
        adicCtrl.clear();
        selectedDepa = null;
        selectedSubd = null;
        selectedClas = null;
        selectedScla = null;
        selectedScla2 = null;
        subdItems = const <JrqSubdModel>[];
        clasItems = const <JrqClasModel>[];
        sclaItems = const <JrqSclaModel>[];
        scla2Items = const <JrqScla2Model>[];
        items = const <DatArtModel>[];
        hasAppliedSearch = false;
        errorText = null;
        filterError = null;
      });
    }

    Future<void> runSearch(StateSetter setDialogState) async {
      final term = searchCtrl.text.trim();
      final sph = parseFilterNumber(sphCtrl.text);
      final cyl = parseFilterNumber(cylCtrl.text);
      final adic = parseFilterNumber(adicCtrl.text);
      if (!hasCriteria()) {
        setDialogState(
          () => errorText =
              'Captura un criterio o selecciona filtros para buscar artículos.',
        );
        return;
      }
      setDialogState(() {
        loadingResults = true;
        errorText = null;
        hasAppliedSearch = true;
      });
      try {
        final found = await datArtApi.fetchArticulos(
          suc: suc,
          sucExact: true,
          art: searchBy == 'ART' && term.isNotEmpty ? term : null,
          upc: searchBy == 'UPC' && term.isNotEmpty ? term : null,
          des: searchBy == 'DES' && term.isNotEmpty ? term : null,
          modelo: searchBy == 'MODELO' && term.isNotEmpty ? term : null,
          depa: selectedDepa,
          subd: selectedSubd,
          clas: selectedClas,
          scla: selectedScla,
          scla2: selectedScla2,
          sph: sph,
          cyl: cyl,
          adic: adic,
          limit: 200,
          view: 'lite',
        );
        if (!mounted) return;
        setDialogState(() {
          items = found;
          if (items.isEmpty) {
            errorText = 'Sin artículos para el criterio capturado.';
          }
        });
      } catch (e) {
        if (!mounted) return;
        setDialogState(
          () => errorText = apiErrorMessage(
            e,
            fallback: 'No se pudo consultar DAT_ART.',
          ),
        );
      } finally {
        if (mounted) {
          setDialogState(() => loadingResults = false);
        }
      }
    }

    final selected = await showDialog<DatArtModel>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (!initialized) {
            initialized = true;
            unawaited(loadDepa(setDialogState));
          }
          final enabled = !loadingResults;
          return AlertDialog(
            title: const Text('Buscar artículo'),
            contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            content: SizedBox(
              width: 1080,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CambioMermaArticuloSearchFilters(
                    searchCtrl: searchCtrl,
                    searchFocus: searchFocus,
                    sphCtrl: sphCtrl,
                    cylCtrl: cylCtrl,
                    adicCtrl: adicCtrl,
                    searchBy: searchBy,
                    enabled: enabled,
                    loadingFilters: loadingFilters,
                    depaItems: depaItems,
                    subdItems: subdItems,
                    clasItems: clasItems,
                    sclaItems: sclaItems,
                    scla2Items: scla2Items,
                    selectedDepa: selectedDepa,
                    selectedSubd: selectedSubd,
                    selectedClas: selectedClas,
                    selectedScla: selectedScla,
                    selectedScla2: selectedScla2,
                    onSearchByChanged: (value) {
                      setDialogState(() => searchBy = value ?? 'DES');
                    },
                    onDepaChanged: (value) async {
                      setDialogState(() => selectedDepa = value);
                      await loadSubd(setDialogState, value);
                    },
                    onSubdChanged: (value) async {
                      setDialogState(() => selectedSubd = value);
                      await loadClas(setDialogState, value);
                    },
                    onClasChanged: (value) async {
                      setDialogState(() => selectedClas = value);
                      await loadScla(setDialogState, value);
                    },
                    onSclaChanged: (value) async {
                      setDialogState(() => selectedScla = value);
                      await loadScla2(setDialogState, value);
                    },
                    onScla2Changed: (value) {
                      setDialogState(() => selectedScla2 = value);
                    },
                    onSearchApply: () => runSearch(setDialogState),
                    onClearSearch: () => clearSearch(setDialogState),
                  ),
                  if ((filterError ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        filterError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                  if ((tipoHint ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Consulta clonada de cotizaciones para sucursal $suc.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (loadingResults) const LinearProgressIndicator(),
                  if ((errorText ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        errorText!,
                        style: TextStyle(
                          color: items.isEmpty ? Colors.black54 : Colors.red,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Flexible(
                    child: _CambioMermaArticuloResultsTable(
                      items: items,
                      loading: loadingResults,
                      hasSearchCriteria: hasAppliedSearch || hasCriteria(),
                      onAdd: (item) => Navigator.of(ctx).pop(item),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
            ],
          );
        },
      ),
    );

    searchCtrl.dispose();
    searchFocus.dispose();
    sphCtrl.dispose();
    cylCtrl.dispose();
    adicCtrl.dispose();
    return selected;
  }

  Future<void> _doScanRecibir() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doRecibirSeleccionados(selectedIords);
      return;
    }
    await _showRecibirRelacionDialog();
  }

  Future<void> _doScanEntregar() async {
    final selectedIords = _selectedIords.toList(growable: false);
    if (selectedIords.isNotEmpty) {
      await _doEntregarSeleccionados(selectedIords);
      return;
    }
    await _showEntregarRelacionDialog();
  }

  Future<OrdenTrabajoColaboradorOption?> _selectColaboradorDialog({
    String? sucHint,
  }) async {
    final suc = _resolveColaboradorSuc(preferredSuc: sucHint);
    if (suc.isEmpty) {
      _showError(
        'No se pudo determinar la sucursal para asignar colaborador. Selecciona una sucursal en el filtro del panel.',
      );
      return null;
    }
    try {
      final colaboradores = await ref
          .read(ordenesTrabajoApiProvider)
          .fetchAsignarColaboradores(suc);
      if (!mounted) return null;
      if (colaboradores.isEmpty) {
        _showError('No hay colaboradores disponibles para la sucursal $suc.');
        return null;
      }

      var selectedId = colaboradores.first.idopv;
      return await showDialog<OrdenTrabajoColaboradorOption>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setStateDialog) => AlertDialog(
            title: const Text('Seleccionar colaborador'),
            content: SizedBox(
              width: 460,
              child: DropdownButtonFormField<String>(
                key: ValueKey('select-colab-$selectedId'),
                initialValue: selectedId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Colaborador ($suc)',
                  border: OutlineInputBorder(),
                ),
                items: colaboradores
                    .map(
                      (item) => DropdownMenuItem<String>(
                        value: item.idopv,
                        child: Text(
                          '${item.idopv} - ${item.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null || value.trim().isEmpty) return;
                  setStateDialog(() => selectedId = value);
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () {
                  final selected = colaboradores.firstWhere(
                    (item) => item.idopv == selectedId,
                    orElse: () => colaboradores.first,
                  );
                  Navigator.of(ctx).pop(selected);
                },
                child: const Text('Aceptar'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return null;
      _showError(
        apiErrorMessage(e, fallback: 'No se pudo cargar colaboradores.'),
      );
      return null;
    }
  }

  Future<OrdenTrabajoLaboratorioOption?> _selectLaboratorioDialog(
    List<OrdenTrabajoLaboratorioOption> laboratorios,
  ) {
    if (laboratorios.isEmpty) return Future.value(null);
    final unique = <int, OrdenTrabajoLaboratorioOption>{};
    for (final lab in laboratorios) {
      if (lab.id <= 0) continue;
      unique.putIfAbsent(lab.id, () => lab);
    }
    final options = unique.values.toList(growable: false)
      ..sort(
        (a, b) =>
            a.lab.trim().toUpperCase().compareTo(b.lab.trim().toUpperCase()),
      );
    if (options.isEmpty) return Future.value(null);

    var selectedId = options.first.id;
    return showDialog<OrdenTrabajoLaboratorioOption>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Seleccionar laboratorio'),
          content: SizedBox(
            width: 460,
            child: DropdownButtonFormField<int>(
              key: ValueKey('select-labor-$selectedId'),
              initialValue: selectedId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Laboratorio',
                border: OutlineInputBorder(),
              ),
              items: options
                  .map(
                    (item) => DropdownMenuItem<int>(
                      value: item.id,
                      child: Text(
                        '${item.id} - ${item.lab}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) {
                if (value == null) return;
                setStateDialog(() => selectedId = value);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final selected = options.firstWhere(
                  (item) => item.id == selectedId,
                  orElse: () => options.first,
                );
                Navigator.of(ctx).pop(selected);
              },
              child: const Text('Aceptar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<OrdenTrabajoIncidenciaOption?> _selectIncidenciaOptionDialog() async {
    final panel = ref.read(_panelProvider).valueOrNull;
    final options =
        (panel?.incidenciaOptions ?? const <OrdenTrabajoIncidenciaOption>[])
            .where((item) => item.id > 0 && item.label.trim().isNotEmpty)
            .toList(growable: false);
    if (options.isEmpty) {
      _showError('No hay motivos de incidencia configurados en DAT_ORD_TMOV.');
      return null;
    }

    var selectedId = options.first.id;
    return showDialog<OrdenTrabajoIncidenciaOption>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Seleccionar motivo de incidencia'),
          content: SizedBox(
            width: 460,
            child: DropdownButtonFormField<int>(
              key: ValueKey('select-incidencia-$selectedId'),
              initialValue: selectedId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Motivo',
                border: OutlineInputBorder(),
              ),
              items: options
                  .map(
                    (item) => DropdownMenuItem<int>(
                      value: item.id,
                      child: Text(
                        '${item.id} - ${item.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) {
                if (value == null) return;
                setStateDialog(() => selectedId = value);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final selected = options.firstWhere(
                  (item) => item.id == selectedId,
                  orElse: () => options.first,
                );
                Navigator.of(ctx).pop(selected);
              },
              child: const Text('Aceptar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _captureCodeWithCamera() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        var locked = false;
        return AlertDialog(
          title: const Text('Escanear por camara'),
          content: SizedBox(
            width: 420,
            height: 420,
            child: MobileScanner(
              controller: MobileScannerController(
                detectionSpeed: DetectionSpeed.noDuplicates,
              ),
              onDetect: (capture) {
                if (locked) return;
                final barcode = capture.barcodes.isNotEmpty
                    ? capture.barcodes.first
                    : null;
                final code = barcode?.rawValue?.trim() ?? '';
                if (code.isEmpty) return;
                locked = true;
                Navigator.of(ctx).pop(code);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _executeAction(
    Future<OrdenTrabajoActionResult> Function() call,
  ) async {
    try {
      final result = await call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message.isEmpty ? 'Accion aplicada' : result.message,
          ),
        ),
      );
      await _reload();
      if (!mounted) return;
    } catch (e) {
      if (!mounted) return;
      _showError(apiErrorMessage(e, fallback: 'No se pudo ejecutar la accion'));
    }
  }

  Future<void> _loadUserContext() async {
    final storage = ref.read(storageProvider);
    final token = await storage.getAccessToken();
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      final currentFilter = ref.read(_filterProvider);
      final initializedFilter = currentFilter.copyWith(
        panelMode: widget.panelMode,
        reportMode: widget.isReportesTaller,
        deferResults: _requiresManualFilterBeforeResults,
        pageSize: _usesEstadoPageSize
            ? 20
            : currentFilter.pageSize <= 0
            ? 25
            : currentFilter.pageSize,
      );
      ref.read(_filterProvider.notifier).state = initializedFilter;
      _restoreFilterInputs(initializedFilter);
      setState(() => _contextReady = true);
      return;
    }

    final payload = _decodeJwt(token);
    final roleId = _asInt(payload['roleId']) ?? 0;
    final username = (payload['username'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    final suc = (payload['suc'] ?? '').toString().trim();
    final isAdmin = roleId == 1 || username == 'ADMIN';
    final roleCode = await _resolveRoleCode(roleId);
    final isSupervisorInventarios = roleCode == 'SUPDEINV';

    if (!mounted) return;
    final currentFilter = ref.read(_filterProvider);
    final shouldClearInventoryIord =
        !widget.isReportesTaller &&
        widget.panelMode == OrdenesTrabajoPanelMode.operativo &&
        (currentFilter.iord ?? '').trim().isNotEmpty &&
        <String>{'INVJEF', 'ANALISTA_INV', 'SUPDEINV'}.contains(roleCode);
    if (!mounted) return;
    final initializedFilter = currentFilter.copyWith(
      iord: shouldClearInventoryIord ? null : currentFilter.iord,
      suc: isSupervisorInventarios ? null : currentFilter.suc,
      panelMode: widget.panelMode,
      reportMode: widget.isReportesTaller,
      deferResults: _requiresManualFilterBeforeResults,
      page: currentFilter.page <= 0 ? 1 : currentFilter.page,
      pageSize: _usesEstadoPageSize
          ? 20
          : currentFilter.pageSize <= 0
          ? 25
          : currentFilter.pageSize,
    );
    ref.read(_filterProvider.notifier).state = initializedFilter;
    _restoreFilterInputs(initializedFilter);
    setState(() {
      _isAdmin = isAdmin;
      _userSuc = suc.toUpperCase();
      _sucCtrl.clear();
      _contextReady = true;
    });
    unawaited(_loadSucursalOptions());
  }

  Future<String?> _resolveRoleCode(int roleId) async {
    if (roleId <= 0) return null;
    try {
      final response = await ref.read(dioProvider).get('/access/roles');
      final payload = response.data;
      final rows = payload is Map && payload['data'] is List
          ? payload['data'] as List
          : payload is List
          ? payload
          : const <dynamic>[];
      for (final row in rows) {
        if (row is! Map) continue;
        final rowRoleId = _asInt(row['IDROL'] ?? row['idRol'] ?? row['id']);
        if (rowRoleId != roleId) continue;
        final roleCode = (row['CODIGO'] ?? row['codigo'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
        return roleCode;
      }
    } catch (_) {
      // La limpieza del filtro es una protección secundaria; no debe impedir
      // la apertura del panel si el catálogo de roles no está disponible.
    }
    return null;
  }

  Map<String, dynamic> _decodeJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return {};
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      return Map<String, dynamic>.from(json.decode(payload) as Map);
    } catch (_) {
      return {};
    }
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  double? _toNum(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _fmtDate(DateTime? date) {
    if (date == null) return '-';
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatHourMinuteValue(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return fallback;
    final parsedDate = DateTime.tryParse(text);
    if (parsedDate != null) {
      final hh = parsedDate.hour.toString().padLeft(2, '0');
      final mm = parsedDate.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    final match = RegExp(r'(\d{2}):(\d{2})').firstMatch(text);
    if (match != null) {
      return '${match.group(1)}:${match.group(2)}';
    }
    return fallback;
  }

  bool _isValidHourMinute(String value) {
    return RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').hasMatch(value.trim());
  }

  String _money(num value) {
    return value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(2);
  }

  String _moneyOrDash(num? value) => value == null ? '—' : _money(value);
}

class _HourMinuteTextInputFormatter extends TextInputFormatter {
  const _HourMinuteTextInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final limited = digits.length > 4 ? digits.substring(0, 4) : digits;
    final buffer = StringBuffer();
    for (var i = 0; i < limited.length; i++) {
      if (i == 2) buffer.write(':');
      buffer.write(limited[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _CambioMermaArticuloSearchFilters extends StatelessWidget {
  const _CambioMermaArticuloSearchFilters({
    required this.searchCtrl,
    required this.searchFocus,
    required this.sphCtrl,
    required this.cylCtrl,
    required this.adicCtrl,
    required this.searchBy,
    required this.enabled,
    required this.loadingFilters,
    required this.depaItems,
    required this.subdItems,
    required this.clasItems,
    required this.sclaItems,
    required this.scla2Items,
    required this.selectedDepa,
    required this.selectedSubd,
    required this.selectedClas,
    required this.selectedScla,
    required this.selectedScla2,
    required this.onSearchByChanged,
    required this.onDepaChanged,
    required this.onSubdChanged,
    required this.onClasChanged,
    required this.onSclaChanged,
    required this.onScla2Changed,
    required this.onSearchApply,
    required this.onClearSearch,
  });

  static const double _filterHeight = 36;
  static const double _filterFontSize = 11;
  static const EdgeInsets _filterPadding = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 8,
  );

  final TextEditingController searchCtrl;
  final FocusNode searchFocus;
  final TextEditingController sphCtrl;
  final TextEditingController cylCtrl;
  final TextEditingController adicCtrl;
  final String searchBy;
  final bool enabled;
  final bool loadingFilters;
  final List<JrqDepaModel> depaItems;
  final List<JrqSubdModel> subdItems;
  final List<JrqClasModel> clasItems;
  final List<JrqSclaModel> sclaItems;
  final List<JrqScla2Model> scla2Items;
  final double? selectedDepa;
  final double? selectedSubd;
  final double? selectedClas;
  final double? selectedScla;
  final double? selectedScla2;
  final ValueChanged<String?> onSearchByChanged;
  final ValueChanged<double?> onDepaChanged;
  final ValueChanged<double?> onSubdChanged;
  final ValueChanged<double?> onClasChanged;
  final ValueChanged<double?> onSclaChanged;
  final ValueChanged<double?> onScla2Changed;
  final VoidCallback onSearchApply;
  final VoidCallback onClearSearch;

  static String _formatOption(double value, String? description) {
    final intValue = value.toInt();
    final left = value == intValue ? intValue.toString() : value.toString();
    final desc = (description ?? '').trim();
    return desc.isEmpty ? left : '$left - $desc';
  }

  @override
  Widget build(BuildContext context) {
    final filtersEnabled = enabled && !loadingFilters;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFD5EEF9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buscar por:',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<String>(
                  initialValue: searchBy,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: _filterPadding,
                    constraints: BoxConstraints.tightFor(height: _filterHeight),
                  ),
                  style: const TextStyle(
                    fontSize: _filterFontSize,
                    color: Colors.black87,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'ART', child: Text('ART')),
                    DropdownMenuItem(value: 'UPC', child: Text('UPC')),
                    DropdownMenuItem(value: 'DES', child: Text('DES')),
                    DropdownMenuItem(value: 'MODELO', child: Text('MODELO')),
                  ],
                  onChanged: filtersEnabled ? onSearchByChanged : null,
                ),
              ),
              SizedBox(
                width: 140,
                child: TextField(
                  controller: searchCtrl,
                  focusNode: searchFocus,
                  enabled: filtersEnabled,
                  onSubmitted: filtersEnabled ? (_) => onSearchApply() : null,
                  style: const TextStyle(fontSize: _filterFontSize),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: _filterPadding,
                    constraints: BoxConstraints.tightFor(height: _filterHeight),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CambioMermaJrqDropdown<JrqDepaModel>(
                label: 'DEP',
                width: 82,
                items: depaItems,
                value: selectedDepa,
                enabled: filtersEnabled,
                itemValue: (item) => item.depa,
                itemLabel: (item) => _formatOption(item.depa, item.ddepa),
                onChanged: onDepaChanged,
              ),
              _CambioMermaJrqDropdown<JrqSubdModel>(
                label: 'SDEP',
                width: 82,
                items: subdItems,
                value: selectedSubd,
                enabled: filtersEnabled && selectedDepa != null,
                itemValue: (item) => item.subd,
                itemLabel: (item) => _formatOption(item.subd, item.dsubd),
                onChanged: onSubdChanged,
              ),
              _CambioMermaJrqDropdown<JrqClasModel>(
                label: 'CLS',
                width: 82,
                items: clasItems,
                value: selectedClas,
                enabled: filtersEnabled && selectedSubd != null,
                itemValue: (item) => item.clas,
                itemLabel: (item) => _formatOption(item.clas, item.dclas),
                onChanged: onClasChanged,
              ),
              _CambioMermaJrqDropdown<JrqSclaModel>(
                label: 'SCLS',
                width: 82,
                items: sclaItems,
                value: selectedScla,
                enabled: filtersEnabled && selectedClas != null,
                itemValue: (item) => item.scla,
                itemLabel: (item) => _formatOption(item.scla, item.dscla),
                onChanged: onSclaChanged,
              ),
              _CambioMermaJrqDropdown<JrqScla2Model>(
                label: 'SCLS2',
                width: 92,
                items: scla2Items,
                value: selectedScla2,
                enabled: filtersEnabled && selectedScla != null,
                itemValue: (item) => item.scla2,
                itemLabel: (item) => _formatOption(item.scla2, item.dscla2),
                onChanged: onScla2Changed,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _CambioMermaMiniField(
                label: 'SPH',
                controller: sphCtrl,
                enabled: filtersEnabled,
              ),
              _CambioMermaMiniField(
                label: 'CYL',
                controller: cylCtrl,
                enabled: filtersEnabled,
              ),
              _CambioMermaMiniField(
                label: 'ADIC',
                controller: adicCtrl,
                enabled: filtersEnabled,
              ),
              IconButton(
                tooltip: 'Buscar',
                onPressed: filtersEnabled ? onSearchApply : null,
                icon: const Icon(Icons.search),
              ),
              IconButton(
                tooltip: 'Limpiar',
                onPressed: filtersEnabled ? onClearSearch : null,
                icon: const Icon(Icons.clear),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CambioMermaMiniField extends StatelessWidget {
  const _CambioMermaMiniField({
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
      width: 72,
      child: TextField(
        controller: controller,
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          isDense: true,
          contentPadding: _CambioMermaArticuloSearchFilters._filterPadding,
        ).copyWith(labelText: label),
        style: const TextStyle(
          fontSize: _CambioMermaArticuloSearchFilters._filterFontSize,
        ),
      ),
    );
  }
}

class _CambioMermaJrqDropdown<T> extends StatelessWidget {
  const _CambioMermaJrqDropdown({
    required this.label,
    required this.width,
    required this.items,
    required this.value,
    required this.enabled,
    required this.itemValue,
    required this.itemLabel,
    required this.onChanged,
  });

  final String label;
  final double width;
  final List<T> items;
  final double? value;
  final bool enabled;
  final double Function(T item) itemValue;
  final String Function(T item) itemLabel;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final menuItems = <DropdownMenuItem<double?>>[
      const DropdownMenuItem<double?>(value: null, child: Text('')),
      ...items.map(
        (item) => DropdownMenuItem<double?>(
          value: itemValue(item),
          child: Text(
            itemLabel(item),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: _CambioMermaArticuloSearchFilters._filterFontSize,
            ),
          ),
        ),
      ),
    ];
    final selectedValue =
        value != null && menuItems.any((item) => item.value == value)
        ? value
        : null;
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<double?>(
        key: ValueKey<double?>(selectedValue),
        initialValue: selectedValue,
        isExpanded: true,
        style: const TextStyle(
          fontSize: _CambioMermaArticuloSearchFilters._filterFontSize,
          color: Colors.black87,
        ),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          contentPadding: _CambioMermaArticuloSearchFilters._filterPadding,
          constraints: const BoxConstraints.tightFor(
            height: _CambioMermaArticuloSearchFilters._filterHeight,
          ),
        ),
        items: menuItems,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}

class _CambioMermaArticuloResultsTable extends StatelessWidget {
  const _CambioMermaArticuloResultsTable({
    required this.items,
    required this.loading,
    required this.hasSearchCriteria,
    required this.onAdd,
  });

  final List<DatArtModel> items;
  final bool loading;
  final bool hasSearchCriteria;
  final ValueChanged<DatArtModel> onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _CambioMermaResultHeader(),
            const Divider(height: 1),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : !hasSearchCriteria
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Ingresa un criterio o selecciona filtros para ver artículos.',
                      ),
                    )
                  : items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Sin resultados para mostrar.'),
                    )
                  : ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final item = items[index];
                        final stock = item.stock == null
                            ? '-'
                            : item.stock!.toStringAsFixed(2);
                        final pvta = item.pvta == null
                            ? '-'
                            : '\$${item.pvta!.toStringAsFixed(2)}';
                        return SizedBox(
                          height: 34,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 40,
                                child: IconButton(
                                  tooltip: 'Agregar',
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    size: 18,
                                  ),
                                  onPressed: () => onAdd(item),
                                ),
                              ),
                              _CambioMermaResultCell(width: 90, text: item.art),
                              _CambioMermaResultCell(
                                width: 120,
                                text: item.upc,
                              ),
                              Expanded(
                                child: _CambioMermaResultCell(
                                  width: null,
                                  text: item.des ?? '-',
                                ),
                              ),
                              _CambioMermaResultCell(width: 100, text: stock),
                              _CambioMermaResultCell(width: 90, text: pvta),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CambioMermaResultHeader extends StatelessWidget {
  const _CambioMermaResultHeader();

  @override
  Widget build(BuildContext context) {
    const headerStyle = TextStyle(fontWeight: FontWeight.w600);
    return SizedBox(
      height: 30,
      child: Row(
        children: const [
          SizedBox(width: 40),
          _CambioMermaResultCell(width: 90, text: 'ART', style: headerStyle),
          _CambioMermaResultCell(width: 120, text: 'UPC', style: headerStyle),
          Expanded(
            child: _CambioMermaResultCell(
              width: null,
              text: 'DES',
              style: headerStyle,
            ),
          ),
          _CambioMermaResultCell(width: 100, text: 'STOCK', style: headerStyle),
          _CambioMermaResultCell(width: 90, text: 'PVTA', style: headerStyle),
        ],
      ),
    );
  }
}

class _CambioMermaResultCell extends StatelessWidget {
  const _CambioMermaResultCell({
    required this.width,
    required this.text,
    this.style,
  });

  final double? width;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final child = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
    if (width == null) {
      return child;
    }
    return SizedBox(width: width, child: child);
  }
}

class _RelacionDialogConfig {
  const _RelacionDialogConfig({
    required this.title,
    required this.helperText,
    required this.submitLabel,
    required this.submitIcon,
    required this.emptySubmitError,
    required this.validateFallbackError,
    required this.executeFallbackError,
    required this.relacionProvider,
    required this.validateOrd,
    required this.executeLote,
    required this.confirmAction,
  });

  final String title;
  final String helperText;
  final String submitLabel;
  final IconData submitIcon;
  final String emptySubmitError;
  final String validateFallbackError;
  final String executeFallbackError;
  final StateProvider<List<OrdenTrabajoEnviarRelacionItem>> relacionProvider;
  final Future<OrdenTrabajoEnviarRelacionItem> Function(String code)
  validateOrd;
  final Future<OrdenTrabajoActionResult> Function(List<String> iords)
  executeLote;
  final Future<bool?> Function(int total) confirmAction;
}

class _OrdenTrabajoToolbarAction {
  const _OrdenTrabajoToolbarAction({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;
}

enum _OrdCambioMermaMode {
  cambioMaterial(1, 9.1),
  merma(2, 9.2);

  const _OrdCambioMermaMode(this.tipom, this.requiredFlow);

  final int tipom;
  final double requiredFlow;

  String get dialogTitle => this == _OrdCambioMermaMode.cambioMaterial
      ? 'Cambio de material'
      : 'Merma';

  String invalidFlowMessage(String iord) {
    if (this == _OrdCambioMermaMode.cambioMaterial) {
      return 'La ORD $iord debe estar en flujo 9.1 con TIPOM=1, o SIN FLUJO para iniciar cambio material.';
    }
    return 'La ORD $iord debe estar en flujo 9.2 con TIPOM=2 para merma.';
  }
}
