import 'dart:typed_data';
import 'dart:convert';

import 'package:archive/archive.dart' as archive;
import 'package:excel/excel.dart' as xls;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/excel_exporter.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/mb52/mb52_api.dart';
import 'package:ioe_app/features/modulos/mb52/mb52_models.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_api.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_models.dart';
import 'package:ioe_app/features/modulos/taller/insumos/insumo_historial_api.dart';
import 'package:ioe_app/features/modulos/taller/insumos/insumo_historial_models.dart';
import 'package:ioe_app/features/modulos/taller/colaboradores_taller/colaboradores_taller_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/data/traspasos_almacenes_api.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/domain/traspaso_almacen_models.dart';
import 'package:ioe_app/features/modulos/traspasos_almacenes/presentation/dialogs/traspaso_articulo_filtros_bar.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';

const _navy = Color(0xFF071326);

class DatJaoInsumoPage extends ConsumerStatefulWidget {
  final String? tipo;

  const DatJaoInsumoPage({super.key, this.tipo});

  @override
  ConsumerState<DatJaoInsumoPage> createState() => _DatJaoInsumoPageState();
}

class _DatJaoInsumoPageState extends ConsumerState<DatJaoInsumoPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final TraspasosAlmacenesApi _traspasosApi;
  late final Mb52Api _mb52Api;
  late final DatArtApi _datArtApi;
  late final JrqApi _jrqApi;
  late final InsumoHistorialApi _insumoHistorialApi;
  late Future<TraspasoAlmacenPageResult> _documents;
  late Future<void> _allowedDepartmentsFuture;

  final _docFilter = TextEditingController();
  final _userFilter = TextEditingController();
  final _dateFilter = TextEditingController();
  final _historyArticleFilter = TextEditingController();
  final _historyFromFilter = TextEditingController();
  final _historyToFilter = TextEditingController();
  String _appliedDoc = '';
  String _appliedUser = '';
  String _appliedDate = '';
  String _selectedBranch = '';
  String _appliedBranch = '';
  TraspasoArticuloFiltros _lastInventoryFilters =
      const TraspasoArticuloFiltros();
  List<JrqDepaModel> _allowedDepartments = const [];
  Map<double, String> _laboratoriesByClass = const {};
  bool _loadingAllowedDepartments = true;
  List<_InventoryRow> _filteredInventory = const [];
  bool _loadingFilteredInventory = false;
  bool _inventorySearched = false;
  String? _inventoryError;
  TraspasoAlmacen? _selectedDocument;
  List<TraspasoAlmacenArticulo> _articles = const [];
  bool _loadingArticles = false;
  bool _articlesError = false;
  bool _exportingExcel = false;
  List<InsumoHistorialItem> _historyItems = const [];
  List<InsumoHistorialCollaborator> _historyCollaborators = const [];
  String _selectedHistoryCollaborator = '';
  int _historyTotal = 0;
  int _historyPage = 1;
  int _historyPageSize = 25;
  bool _loadingHistory = false;
  final Set<String> _selectedArticles = {};
  final Map<String, TextEditingController> _downloadQuantities = {};
  final Map<String, String> _downloadCollaborators = {};
  List<ColaboradorTaller> _workshopCollaborators = const [];
  String? _selectedCollaborator;
  bool _downloading = false;
  String? _historyError;
  String _appliedHistoryCollaborator = '';
  String _appliedHistoryArticle = '';
  String _appliedHistoryFrom = '';
  String _appliedHistoryTo = '';

  String get _frontCode => switch (widget.tipo?.toUpperCase()) {
    'MAQUILADO' => 'DAT_JAO_INSUMO_MAQUILADO',
    'BISELADO' => 'DAT_JAO_INSUMO_BISELADO',
    _ => 'DAT_JAO_INSUMO',
  };

  EffectiveFrontCrudQuery get _permissionQuery => EffectiveFrontCrudQuery(
    frontCode: _frontCode,
    backendCode: 'traspasos-almacenes',
  );

  Future<EffectiveFrontCrudPermission> _readPermission() =>
      ref.read(effectiveFrontCrudPermissionProvider(_permissionQuery).future);

  String get _branch =>
      (ref.read(authControllerProvider).suc ?? '').trim().toUpperCase();

  double? get _tipoClase => switch (widget.tipo?.toUpperCase()) {
    'MAQUILADO' => 30201,
    'BISELADO' => 30202,
    _ => null,
  };

  Future<void> _loadAllowedDepartments() async {
    try {
      final departments = await _jrqApi.fetchDepa();
      final allowed = departments.where((item) {
        final label = _normalize(item.ddepa ?? '');
        return label.contains('TALLER') ||
            label.contains('BISELADO') ||
            label.contains('MAQUILADO') ||
            label.contains('MAQUILA');
      }).toList();
      final workshop = departments.where((item) => item.depa == 3).firstOrNull;
      Map<double, String> laboratories = const {};
      if (workshop != null) {
        final subdepartments = await _jrqApi.fetchSubd(depa: workshop.depa);
        final insumos = subdepartments
            .where((item) => item.subd == 302)
            .firstOrNull;
        if (insumos != null) {
          final classes = await _jrqApi.fetchClas(subd: insumos.subd);
          laboratories = {
            for (final item in classes)
              if (item.clas == 30201 || item.clas == 30202)
                item.clas: (item.dclas ?? '').trim(),
          };
        }
      }
      if (mounted) {
        setState(() {
          _allowedDepartments = allowed;
          _laboratoriesByClass = laboratories;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _inventoryError =
              'No se pudieron cargar las jerarquías de artículos.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAllowedDepartments = false);
    }
  }

  Future<void> _applyInventoryFilters(TraspasoArticuloFiltros filters) async {
    _lastInventoryFilters = filters;
    await _allowedDepartmentsFuture;
    if (!mounted) return;
    setState(() {
      _loadingFilteredInventory = true;
      _inventorySearched = true;
      _inventoryError = null;
      _appliedBranch = _selectedBranch;
    });
    try {
      final permitted = _allowedDepartments.map((item) => item.depa).toSet();
      if (filters.depa != null && !permitted.contains(filters.depa)) {
        setState(() => _filteredInventory = const []);
        return;
      }
      if (_allowedDepartments.isEmpty) {
        throw StateError(
          'No hay jerarquías permitidas de Taller, Biselado o Maquilado.',
        );
      }
      final departments = filters.depa == null
          ? _allowedDepartments
          : _allowedDepartments
                .where((item) => item.depa == filters.depa)
                .toList();
      final queryText = filters.buscar.trim();
      final allArticles = <DatArtModel>[];
      for (final department in departments) {
        final classFilters = _tipoClase != null
            ? (department.depa == 3 ? [_tipoClase!] : const <double>[])
            : department.depa == 3 && filters.subd == 302
            ? (filters.clas == null
                  ? const [30201.0, 30202.0]
                  : (filters.clas == 30201 || filters.clas == 30202
                        ? [filters.clas!]
                        : const <double>[]))
            : <double?>[filters.clas];
        for (final classFilter in classFilters) {
          var page = 1;
          DatArtPagedResult result;
          do {
            result = await _datArtApi.fetchArticulosPaged(
              suc: _appliedBranch,
              sucExact: _appliedBranch.isNotEmpty,
              art: filters.buscarPor == 'ART' && queryText.isNotEmpty
                  ? queryText
                  : null,
              upc: filters.buscarPor == 'UPC' && queryText.isNotEmpty
                  ? queryText
                  : null,
              des: filters.buscarPor == 'DES' && queryText.isNotEmpty
                  ? queryText
                  : null,
              modelo: filters.buscarPor == 'MODELO' && queryText.isNotEmpty
                  ? queryText
                  : null,
              depa: department.depa,
              subd: filters.subd,
              clas: classFilter,
              scla: filters.scla,
              scla2: filters.scla2,
              sph: filters.sph,
              cyl: filters.cyl,
              adic: filters.adic,
              page: page,
              limit: 100,
            );
            allArticles.addAll(result.items);
            page++;
          } while (result.hasMore && page <= 20);
        }
      }
      final stocks = await _fetchInventory();
      final downloadedByArticle = await _insumoHistorialApi.fetchSummary(
        _appliedBranch.isEmpty ? _branch : _appliedBranch,
      );
      final stockByArticle = <String, double>{};
      for (final stock in stocks) {
        if ((stock.almacen ?? '').trim().toUpperCase() != 'T001') continue;
        final article = (stock.art ?? '').trim();
        if (article.isEmpty) continue;
        stockByArticle[article] = stock.stockTotalCtda ?? stock.ctdaSum ?? 0;
      }
      final unique = <String, DatArtModel>{};
      for (final article in allArticles) {
        unique.putIfAbsent(article.art, () => article);
      }
      if (!mounted) return;
      setState(() {
        _selectedArticles.clear();
        for (final controller in _downloadQuantities.values) {
          controller.dispose();
        }
        _downloadQuantities.clear();
        _filteredInventory =
            unique.values
                .map(
                  (article) => _InventoryRow(
                    article: article,
                    quantity: stockByArticle[article.art] ?? 0,
                    laboratory: _laboratoryLabel(article),
                    downloaded: downloadedByArticle[article.art] ?? 0,
                  ),
                )
                .toList()
              ..sort((a, b) => a.article.art.compareTo(b.article.art));
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _filteredInventory = const [];
          _inventoryError = error is StateError
              ? error.message.toString()
              : 'No se pudo consultar el inventario de las jerarquías seleccionadas.';
        });
      }
    } finally {
      if (mounted) setState(() => _loadingFilteredInventory = false);
    }
  }

  Future<void> _clearInventoryFilters() async {
    setState(() {
      _filteredInventory = const [];
      _inventorySearched = false;
      _inventoryError = null;
      _appliedBranch = _selectedBranch;
    });
  }

  String _normalize(String value) => value
      .toUpperCase()
      .replaceAll('Á', 'A')
      .replaceAll('É', 'E')
      .replaceAll('Í', 'I')
      .replaceAll('Ó', 'O')
      .replaceAll('Ú', 'U');

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    final dio = ref.read(dioProvider);
    _traspasosApi = TraspasosAlmacenesApi(
      dio,
      frontCode: _frontCode,
      permissionReader: _readPermission,
    );
    _mb52Api = Mb52Api(dio, frontCode: _frontCode);
    _datArtApi = DatArtApi(dio, readFront: _frontCode);
    _jrqApi = JrqApi(dio, front: _frontCode);
    _insumoHistorialApi = InsumoHistorialApi(
      dio,
      frontCode: _frontCode,
      permissionReader: _readPermission,
    );
    _selectedBranch = _branch;
    _appliedBranch = _branch;
    if (widget.tipo != null) _loadWorkshopCollaborators();
    _documents = _fetchDocuments();
    _allowedDepartmentsFuture = _loadAllowedDepartments();
    if (widget.tipo == null) _loadInsumoHistory();
  }

  Future<void> _loadWorkshopCollaborators() async {
    try {
      final result = await ColaboradoresTallerApi(
        ref.read(dioProvider),
      ).listar(frontCode: _frontCode);
      final kind = widget.tipo?.toUpperCase();
      final branch = (_selectedBranch.isEmpty ? _branch : _selectedBranch)
          .toUpperCase();
      final matches = result.items.where((item) {
        final department = _normalize(item.departamento).trim();
        return item.estatus.toUpperCase() == 'ACTIVO' &&
            item.suc.toUpperCase() == branch &&
            (kind == 'BISELADO'
                ? department == 'BISELADO'
                : kind == 'MAQUILADO'
                ? department == 'TALLER'
                : department == 'TALLER' || department == 'BISELADO');
      }).toList();
      if (!mounted) return;
      setState(() {
        _workshopCollaborators = matches;
        _selectedCollaborator = matches.firstOrNull?.idopv;
      });
    } catch (_) {}
  }

  Future<TraspasoAlmacenPageResult> _fetchDocuments() => _traspasosApi.fetch(
    tipo: 'T001',
    page: 1,
    limit: 100,
    doc: _appliedDoc,
    usuario: _appliedUser,
    estatus: 'COMPLETADO',
    fecha: _appliedDate,
    sucursal: _appliedBranch,
  );

  Future<List<DatMb52ResumenModel>> _fetchInventory() => _mb52Api.fetchResumen(
    Mb52Filtros(
      sucs: _appliedBranch.isEmpty ? null : [_appliedBranch],
      almacenes: const ['T001'],
    ),
  );

  Future<void> _loadInsumoHistory() async {
    setState(() {
      _loadingHistory = true;
      _historyError = null;
    });
    try {
      final sucursal = _selectedBranch.isEmpty ? _branch : _selectedBranch;
      final collaborators = await _insumoHistorialApi.fetchCollaborators(
        sucursal: sucursal,
        articulo: _appliedHistoryArticle,
        desde: _appliedHistoryFrom,
        hasta: _appliedHistoryTo,
      );
      var selectedCollaborator = _appliedHistoryCollaborator;
      if (selectedCollaborator.isNotEmpty &&
          !collaborators.any((item) => item.id == selectedCollaborator)) {
        selectedCollaborator = '';
      }
      final result = await _insumoHistorialApi.fetchHistory(
        sucursal: sucursal,
        colaborador: selectedCollaborator,
        articulo: _appliedHistoryArticle,
        desde: _appliedHistoryFrom,
        hasta: _appliedHistoryTo,
        page: _historyPage,
        limit: _historyPageSize,
      );
      if (!mounted) return;
      setState(() {
        _historyCollaborators = collaborators;
        _selectedHistoryCollaborator = selectedCollaborator;
        _appliedHistoryCollaborator = selectedCollaborator;
        _historyItems = result.items;
        _historyTotal = result.total;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _historyItems = const [];
        _historyError =
            'No se pudo cargar el historial. Verifica que la tabla INSUMO_HIST esté creada.';
      });
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  void _applyHistoryFilters() {
    setState(() {
      _appliedHistoryCollaborator = _selectedHistoryCollaborator;
      _appliedHistoryArticle = _historyArticleFilter.text.trim();
      _appliedHistoryFrom = _historyDateForApi(_historyFromFilter.text);
      _appliedHistoryTo = _historyDateForApi(_historyToFilter.text);
      _historyPage = 1;
    });
    _loadInsumoHistory();
  }

  void _clearHistoryFilters() {
    _historyArticleFilter.clear();
    _historyFromFilter.clear();
    _historyToFilter.clear();
    setState(() {
      _appliedHistoryCollaborator = '';
      _selectedHistoryCollaborator = '';
      _appliedHistoryArticle = '';
      _appliedHistoryFrom = '';
      _appliedHistoryTo = '';
      _historyPage = 1;
    });
    _loadInsumoHistory();
  }

  String _historyDateForApi(String input) {
    final value = input.trim();
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value);
    if (match == null) return value;
    return '${match.group(3)}-${match.group(2)}-${match.group(1)}';
  }

  int get _historyPageCount =>
      _historyTotal == 0 ? 1 : (_historyTotal / _historyPageSize).ceil();

  void _setHistoryPage(int page) {
    if (page < 1 || page > _historyPageCount || page == _historyPage) return;
    setState(() => _historyPage = page);
    _loadInsumoHistory();
  }

  void _setHistoryPageSize(int pageSize) {
    if (pageSize == _historyPageSize) return;
    setState(() {
      _historyPageSize = pageSize;
      _historyPage = 1;
    });
    _loadInsumoHistory();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _docFilter.dispose();
    _userFilter.dispose();
    _dateFilter.dispose();
    _historyArticleFilter.dispose();
    _historyFromFilter.dispose();
    _historyToFilter.dispose();
    super.dispose();
  }

  void _refresh() {
    if (widget.tipo == null) {
      final selected = _selectedDocument;
      setState(() => _documents = _fetchDocuments());
      if (selected != null) _loadArticles(selected);
      _loadInsumoHistory();
    } else if (_inventorySearched) {
      _applyInventoryFilters(_lastInventoryFilters);
    }
  }

  void _applyDocumentFilters() {
    setState(() {
      _appliedDoc = _docFilter.text.trim();
      _appliedUser = _userFilter.text.trim();
      _appliedDate = _dateFilter.text.trim();
      _appliedBranch = _selectedBranch;
      _selectedDocument = null;
      _articles = const [];
      _documents = _fetchDocuments();
    });
  }

  void _clearDocumentFilters() {
    _docFilter.clear();
    _userFilter.clear();
    _dateFilter.clear();
    setState(() {
      _appliedDoc = '';
      _appliedUser = '';
      _appliedDate = '';
      _selectedBranch = _branch;
      _appliedBranch = _branch;
      _selectedDocument = null;
      _articles = const [];
      _documents = _fetchDocuments();
    });
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    _dateFilter.text =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {});
  }

  Future<void> _selectDocument(TraspasoAlmacen document) async {
    setState(() {
      _selectedDocument = document;
      _articles = const [];
      _articlesError = false;
    });
    await _loadArticles(document);
  }

  Future<void> _loadArticles(TraspasoAlmacen document) async {
    setState(() {
      _loadingArticles = true;
      _articlesError = false;
    });
    try {
      final items = await _traspasosApi.fetchArticles(document.doc);
      if (!mounted || _selectedDocument?.doc != document.doc) return;
      setState(() {
        _articles = items;
        _loadingArticles = false;
      });
    } catch (_) {
      if (!mounted || _selectedDocument?.doc != document.doc) return;
      setState(() {
        _articlesError = true;
        _loadingArticles = false;
      });
    }
  }

  Future<void> _exportActiveTabToExcel() async {
    if (_exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      final workbook = widget.tipo == null
          ? switch (_tabs.index) {
              0 => await _documentsWorkbook(),
              1 => _inventoryWorkbook(),
              _ => await _historyWorkbook(),
            }
          : _inventoryWorkbook();
      if (workbook == null || !mounted) return;
      final encoded = workbook.encode();
      if (encoded == null || encoded.isEmpty) {
        _showExportMessage('No se pudo generar el archivo Excel.');
        return;
      }
      final bytes = _addExcelFilters(Uint8List.fromList(encoded));
      final filename = _excelFilename(
        widget.tipo == null
            ? _tabFileName(_tabs.index)
            : 'INVENTARIO_${widget.tipo}',
      );
      final saved = await getExcelExporter().save(
        Uint8List.fromList(bytes),
        filename,
      );
      if (!mounted) return;
      _showExportMessage(
        saved ? 'Excel descargado: $filename' : 'Descarga cancelada.',
      );
    } catch (error) {
      if (mounted) _showExportMessage('No se pudo descargar el Excel: $error');
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  Future<xls.Excel?> _documentsWorkbook() async {
    final result = await _documents;
    final documents = result.items
        .where((item) => item.estatus == 'COMPLETADO')
        .toList();
    if (documents.isEmpty) {
      _showExportMessage('No hay documentos para exportar con esos filtros.');
      return null;
    }
    final workbook = xls.Excel.createExcel();
    final sheet = workbook['DOCUMENTOS'];
    _appendExcelRow(sheet, const [
      'DOCUMENTO',
      'FECHA',
      'ESTATUS',
      'SUCURSAL ORIGEN',
      'ALMACEN ORIGEN',
      'SUCURSAL DESTINO',
      'ALMACEN DESTINO',
      'CANTIDAD',
      'IMPORTE',
      'USUARIO',
    ]);
    for (final document in documents) {
      _appendExcelRow(sheet, [
        document.doc,
        _date(document.fecha),
        document.estatus,
        document.sucursalSalida,
        document.almacenSalida,
        document.sucursalEntrada,
        document.almacenEntrada,
        document.cantidad,
        document.importe,
        document.colaboradorRecibio,
      ]);
    }
    _formatExcelSheet(sheet);

    if (_selectedDocument != null && _articles.isNotEmpty) {
      final detail = workbook['DETALLE DOC'];
      _appendExcelRow(detail, const [
        'DOCUMENTO',
        'ARTICULO',
        'DESCRIPCION',
        'LABORATORIO',
        'COLABORADOR QUE RECIBIO',
        'EXISTENCIA TALLER',
        'CANTIDAD',
        'IMPORTE UNITARIO',
        'TOTAL',
      ]);
      for (final item in _articles) {
        _appendExcelRow(detail, [
          item.documento,
          item.articulo,
          item.descripcion,
          item.laboratorio,
          item.colaboradorRecibio.isNotEmpty
              ? item.colaboradorRecibio
              : item.colaboradorId,
          item.existenciaDestino,
          item.cantidad,
          item.costo,
          item.importe,
        ]);
      }
      _formatExcelSheet(detail);
    }
    _deleteDefaultSheet(workbook, 'DOCUMENTOS');
    return workbook;
  }

  xls.Excel? _inventoryWorkbook() {
    if (!_inventorySearched || _filteredInventory.isEmpty) {
      _showExportMessage('No hay inventario filtrado para exportar.');
      return null;
    }
    final workbook = xls.Excel.createExcel();
    final sheet = workbook['INVENTARIO'];
    _appendExcelRow(sheet, const [
      'ARTICULO',
      'DESCRIPCION',
      'LABORATORIO',
      'EXISTENCIA DISPONIBLE',
      'ARTICULOS DESCARGADOS',
    ]);
    for (final row in _filteredInventory) {
      _appendExcelRow(sheet, [
        row.article.art,
        row.article.des ?? '',
        row.laboratory,
        row.quantity,
        row.downloaded,
      ]);
    }
    _formatExcelSheet(sheet);
    _deleteDefaultSheet(workbook, 'INVENTARIO');
    return workbook;
  }

  Future<xls.Excel?> _historyWorkbook() async {
    const limit = 200;
    final firstPage = await _insumoHistorialApi.fetchHistory(
      sucursal: _selectedBranch.isEmpty ? _branch : _selectedBranch,
      colaborador: _appliedHistoryCollaborator,
      articulo: _appliedHistoryArticle,
      desde: _appliedHistoryFrom,
      hasta: _appliedHistoryTo,
      page: 1,
      limit: limit,
    );
    final items = [...firstPage.items];
    final pageCount = (firstPage.total / limit).ceil();
    for (var page = 2; page <= pageCount; page++) {
      final result = await _insumoHistorialApi.fetchHistory(
        sucursal: _selectedBranch.isEmpty ? _branch : _selectedBranch,
        colaborador: _appliedHistoryCollaborator,
        articulo: _appliedHistoryArticle,
        desde: _appliedHistoryFrom,
        hasta: _appliedHistoryTo,
        page: page,
        limit: limit,
      );
      items.addAll(result.items);
    }
    if (items.isEmpty) {
      _showExportMessage('No hay descargas para exportar con esos filtros.');
      return null;
    }
    final workbook = xls.Excel.createExcel();
    final sheet = workbook['HISTORIAL DESCARGAS'];
    _appendExcelRow(sheet, const [
      'ID',
      'SUCURSAL',
      'LABORATORIO',
      'ARTICULO',
      'DESCRIPCION',
      'CANTIDAD',
      'COLABORADOR',
      'FECHA Y HORA',
    ]);
    for (final item in items) {
      _appendExcelRow(sheet, [
        item.id,
        item.sucursal,
        item.laboratorio,
        item.articulo,
        item.descripcion,
        item.cantidad,
        item.colaborador,
        _dateTime(item.fecha),
      ]);
    }
    _formatExcelSheet(sheet);
    _deleteDefaultSheet(workbook, 'HISTORIAL DESCARGAS');
    return workbook;
  }

  void _appendExcelRow(xls.Sheet sheet, List<dynamic> values) {
    sheet.appendRow(values.map(_excelValue).toList(growable: false));
  }

  void _formatExcelSheet(xls.Sheet sheet) {
    final headerStyle = xls.CellStyle(
      backgroundColorHex: xls.ExcelColor.fromHexString('FF071326'),
      fontColorHex: xls.ExcelColor.white,
      bold: true,
      fontSize: 11,
      verticalAlign: xls.VerticalAlign.Center,
    );
    final evenRowStyle = xls.CellStyle(
      backgroundColorHex: xls.ExcelColor.fromHexString('FFEAF0F6'),
      fontColorHex: xls.ExcelColor.fromHexString('FF1F2937'),
      verticalAlign: xls.VerticalAlign.Center,
    );
    final oddRowStyle = xls.CellStyle(
      backgroundColorHex: xls.ExcelColor.white,
      fontColorHex: xls.ExcelColor.fromHexString('FF1F2937'),
      verticalAlign: xls.VerticalAlign.Center,
    );
    for (var row = 0; row < sheet.maxRows; row++) {
      final style = row == 0
          ? headerStyle
          : row.isEven
          ? evenRowStyle
          : oddRowStyle;
      for (var column = 0; column < sheet.maxColumns; column++) {
        sheet
                .cell(
                  xls.CellIndex.indexByColumnRow(
                    columnIndex: column,
                    rowIndex: row,
                  ),
                )
                .cellStyle =
            style;
      }
      sheet.setRowHeight(row, row == 0 ? 24 : 20);
    }
    for (var column = 0; column < sheet.maxColumns; column++) {
      sheet.setColumnAutoFit(column);
    }
  }

  Uint8List _addExcelFilters(Uint8List bytes) {
    final zipped = archive.ZipDecoder().decodeBytes(bytes);
    final worksheetFiles = zipped.files
        .where(
          (file) =>
              RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(file.name),
        )
        .toList();
    for (final file in worksheetFiles) {
      final contents = file.content;
      if (contents is! List<int>) continue;
      final xml = utf8.decode(contents);
      if (xml.contains('<autoFilter') || !xml.contains('</sheetData>')) {
        continue;
      }
      final cellReferences = RegExp(
        r'<c\b[^>]*\br="([A-Z]+)(\d+)"',
      ).allMatches(xml);
      if (cellReferences.isEmpty) continue;
      var maxColumn = 0;
      var maxRow = 0;
      for (final match in cellReferences) {
        final column = _excelColumnNumber(match.group(1)!);
        final row = int.tryParse(match.group(2)!) ?? 0;
        if (column > maxColumn) maxColumn = column;
        if (row > maxRow) maxRow = row;
      }
      if (maxColumn == 0 || maxRow == 0) continue;
      final endColumn = _excelColumnName(maxColumn);
      final filteredXml = xml.replaceFirst(
        '</sheetData>',
        '</sheetData><autoFilter ref="A1:$endColumn$maxRow"/>',
      );
      final updatedBytes = Uint8List.fromList(utf8.encode(filteredXml));
      zipped.addFile(
        archive.ArchiveFile(file.name, updatedBytes.length, updatedBytes),
      );
    }
    final output = archive.ZipEncoder().encode(zipped);
    if (output == null) {
      throw StateError('No se pudieron aplicar filtros Excel.');
    }
    return Uint8List.fromList(output);
  }

  int _excelColumnNumber(String column) {
    var number = 0;
    for (final code in column.codeUnits) {
      number = number * 26 + code - 64;
    }
    return number;
  }

  String _excelColumnName(int number) {
    var remaining = number;
    var name = '';
    while (remaining > 0) {
      final digit = (remaining - 1) % 26;
      name = String.fromCharCode(65 + digit) + name;
      remaining = (remaining - digit - 1) ~/ 26;
    }
    return name;
  }

  xls.CellValue _excelValue(dynamic value) {
    if (value == null) return xls.TextCellValue('');
    if (value is int) return xls.IntCellValue(value);
    if (value is num) return xls.DoubleCellValue(value.toDouble());
    if (value is bool) return xls.BoolCellValue(value);
    return xls.TextCellValue(value.toString());
  }

  void _deleteDefaultSheet(xls.Excel workbook, String defaultSheet) {
    if (workbook.tables.containsKey('Sheet1')) workbook.delete('Sheet1');
    workbook.setDefaultSheet(defaultSheet);
  }

  String _excelFilename(String tab) {
    final now = DateTime.now();
    final timestamp =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
    return 'DAT_JAO_INSUMO_${tab}_$timestamp.xlsx';
  }

  String _tabFileName(int index) => switch (index) {
    0 => 'DOCUMENTOS',
    1 => 'INVENTARIO',
    _ => 'HISTORIAL_DESCARGAS',
  };

  void _showExportMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final permissionState = ref.watch(
      effectiveFrontCrudPermissionProvider(_permissionQuery),
    );
    if (permissionState.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final permission = permissionState.value;
    if (permissionState.hasError || permission?.canRead != true) {
      return const Scaffold(
        body: Center(
          child: Text('No tienes permiso de lectura para este módulo.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: Text(
          widget.tipo == null ? 'Insumos de Taller' : 'Insumos ${widget.tipo}',
        ),
        actions: [
          IconButton(
            tooltip: 'Descargar Excel de la pestaña actual',
            onPressed: _exportingExcel ? null : _exportActiveTabToExcel,
            icon: _exportingExcel
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download),
          ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: widget.tipo == null
            ? TabBar(
                controller: _tabs,
                isScrollable: false,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                tabs: const [
                  Tab(text: 'Documentos'),
                  Tab(text: 'Inventario'),
                  Tab(text: 'Historial de descargas'),
                ],
              )
            : null,
      ),
      body: widget.tipo == null
          ? TabBarView(
              controller: _tabs,
              children: [
                _documentsTab(colors),
                _inventoryTab(colors, canCreate: permission!.canCreate),
                _historyTab(colors),
              ],
            )
          : _inventoryTab(colors, canCreate: permission!.canCreate),
    );
  }

  Widget _documentsTab(ColorScheme colors) => Column(
    children: [
      _documentFilters(),
      const Divider(height: 1),
      Expanded(
        child: FutureBuilder<TraspasoAlmacenPageResult>(
          future: _documents,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _message(
                Icons.cloud_off_outlined,
                'No se pudieron cargar los documentos.',
                action: () => setState(() => _documents = _fetchDocuments()),
              );
            }
            final documents =
                (snapshot.data?.items ?? const <TraspasoAlmacen>[])
                    .where((item) => item.estatus.toUpperCase() == 'COMPLETADO')
                    .toList();
            return Row(
              children: [
                SizedBox(width: 360, child: _documentList(documents, colors)),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(child: _documentDetail()),
              ],
            );
          },
        ),
      ),
    ],
  );

  Widget _documentFilters() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          _filterField(_docFilter, 'Documento', 170),
          _filterField(_userFilter, 'Usuario', 170),
          _branchDropdown(190),
          SizedBox(
            width: 165,
            child: TextField(
              controller: _dateFilter,
              readOnly: true,
              onTap: _chooseDate,
              decoration: const InputDecoration(
                labelText: 'Fecha',
                suffixIcon: Icon(Icons.calendar_month_outlined),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _applyDocumentFilters,
            icon: const Icon(Icons.search),
            label: const Text('Aplicar filtros'),
          ),
          OutlinedButton.icon(
            onPressed: _clearDocumentFilters,
            icon: const Icon(Icons.close),
            label: const Text('Limpiar'),
          ),
        ],
      ),
    ),
  );

  Widget _branchDropdown(double width) => ref
      .watch(sucursalesForFrontProvider(_frontCode))
      .when(
        loading: () => SizedBox(
          width: width,
          child: const LinearProgressIndicator(minHeight: 2),
        ),
        error: (_, _) =>
            SizedBox(width: width, child: const Text('Sucursal no disponible')),
        data: (sucursales) {
          final branches = <SucursalModel>[...sucursales];
          if (_selectedBranch.isNotEmpty &&
              !branches.any((item) => item.suc == _selectedBranch)) {
            branches.insert(0, SucursalModel(suc: _selectedBranch));
          }
          return SizedBox(
            width: width,
            child: DropdownButtonFormField<String>(
              initialValue: _selectedBranch,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Sucursal',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                const DropdownMenuItem(value: '', child: Text('Todas')),
                ...branches.map(
                  (item) => DropdownMenuItem(
                    value: item.suc,
                    child: Text(
                      item.desc?.isNotEmpty == true
                          ? '${item.suc} - ${item.desc}'
                          : item.suc,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (value) => setState(() {
                _selectedBranch = value ?? '';
                _historyPage = 1;
              }),
            ),
          );
        },
      );

  Widget _documentList(
    List<TraspasoAlmacen> documents,
    ColorScheme colors,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Row(
          children: [
            Icon(Icons.view_list_outlined, color: colors.primary),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Documentos de traspaso',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${documents.length}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
      ),
      const Divider(height: 1),
      Expanded(
        child: documents.isEmpty
            ? const Center(child: Text('Sin documentos para los filtros.'))
            : ListView.separated(
                itemCount: documents.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final document = documents[index];
                  final selected = _selectedDocument?.doc == document.doc;
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                    child: Material(
                      color: selected ? _navy : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                        side: BorderSide(
                          color: selected ? _navy : colors.outlineVariant,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _selectDocument(document),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.description_outlined,
                                size: 19,
                                color: selected
                                    ? Colors.white
                                    : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${document.doc} · ${document.sucursalEntrada} · ${document.estatus} · ${_date(document.fecha)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : colors.onSurface,
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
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
    ],
  );

  Widget _documentDetail() {
    final document = _selectedDocument;
    if (document == null) {
      return _message(
        Icons.inventory_2_outlined,
        'Selecciona un documento para ver el detalle.',
      );
    }
    if (_loadingArticles) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_articlesError) {
      return _message(
        Icons.cloud_off_outlined,
        'No se pudo cargar el detalle del documento.',
        action: () => _loadArticles(document),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _documentHeader(document),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Artículos: ${_articles.length}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Actualizar detalle',
                onPressed: () => _loadArticles(document),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Expanded(
            child: _articles.isEmpty
                ? const Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Sin artículos capturados.'),
                    ),
                  )
                : _articleTable(),
          ),
        ],
      ),
    );
  }

  Widget _documentHeader(TraspasoAlmacen document) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Wrap(
      spacing: 18,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'DOC: ${document.doc}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        _headerValue('Estatus', document.estatus),
        _headerValue(
          'Origen',
          '${document.sucursalSalida} · ${document.almacenSalida}',
        ),
        _headerValue(
          'Destino',
          '${document.sucursalEntrada} · ${document.almacenEntrada}',
        ),
        _headerValue('Cantidad', _quantity(document.cantidad)),
        _headerValue('Importe', '\$${document.importe.toStringAsFixed(2)}'),
        _headerValue('Colaborador que recibió', _documentReceiver),
      ],
    ),
  );

  String get _documentReceiver {
    final receivers = _articles
        .map((item) {
          final name = item.colaboradorRecibio.trim();
          return name.isNotEmpty ? name : item.colaboradorId.trim();
        })
        .where((name) => name.isNotEmpty)
        .toSet();
    return receivers.isEmpty ? '—' : receivers.join(', ');
  }

  Widget _articleTable() => SingleChildScrollView(
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 28,
        horizontalMargin: 18,
        headingRowHeight: 46,
        dataRowMinHeight: 46,
        dataRowMaxHeight: 52,
        dividerThickness: 1,
        columns: const [
          DataColumn(label: Text('Artículo')),
          DataColumn(label: Text('Descripción')),
          DataColumn(label: Text('Laboratorio')),
          DataColumn(label: Text('Existencia Taller'), numeric: true),
          DataColumn(label: Text('Cantidad'), numeric: true),
          DataColumn(label: Text('Importe'), numeric: true),
          DataColumn(label: Text('Total'), numeric: true),
        ],
        rows: _articles
            .map(
              (item) => DataRow(
                cells: [
                  DataCell(Text(item.articulo)),
                  DataCell(
                    SizedBox(
                      width: 300,
                      child: Text(
                        item.descripcion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(item.laboratorio.isEmpty ? '—' : item.laboratorio),
                  ),
                  DataCell(Text(_quantity(item.existenciaDestino))),
                  DataCell(Text(_quantity(item.cantidad))),
                  DataCell(Text('\$${item.costo.toStringAsFixed(2)}')),
                  DataCell(Text('\$${item.importe.toStringAsFixed(2)}')),
                ],
              ),
            )
            .toList(),
      ),
    ),
  );

  Widget _inventoryTab(ColorScheme colors, {required bool canCreate}) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: TraspasoArticuloFiltrosBar(
              key: ValueKey('insumos-$_selectedBranch'),
              front: _frontCode,
              sucursal: _selectedBranch,
              initialDepa: 3,
              initialSubd: 302,
              autoApply: true,
              sucursalOptions: ref
                  .watch(sucursalesForFrontProvider(_frontCode))
                  .maybeWhen(
                    data: (branches) => branches
                        .map(
                          (branch) => (
                            branch.suc,
                            branch.desc?.isNotEmpty == true
                                ? '${branch.suc} - ${branch.desc}'
                                : branch.suc,
                          ),
                        )
                        .toList(),
                    orElse: () => const <(String, String)>[],
                  ),
              onSucursalChanged: (branch) {
                setState(() {
                  _selectedArticles.clear();
                  _downloadCollaborators.clear();
                  for (final controller in _downloadQuantities.values) {
                    controller.dispose();
                  }
                  _downloadQuantities.clear();
                  _selectedCollaborator = null;
                  _selectedBranch = branch;
                  _appliedBranch = branch;
                  _historyPage = 1;
                  _filteredInventory = const [];
                  _inventorySearched = false;
                });
                if (widget.tipo != null) _loadWorkshopCollaborators();
                if (widget.tipo == null) {
                  _loadInsumoHistory();
                }
              },
              busy: _loadingFilteredInventory || _loadingAllowedDepartments,
              onApply: _applyInventoryFilters,
              onClear: _clearInventoryFilters,
            ),
          ),
        ),
      ),
      const Divider(height: 1),
      if (widget.tipo != null && _selectedArticles.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Text('${_selectedArticles.length} artículo(s) configurados'),
              const Spacer(),
              FilledButton.icon(
                onPressed: _downloading || !canCreate ? null : _confirmDownload,
                icon: const Icon(Icons.download),
                label: Text(
                  _downloading ? 'Descargando…' : 'Confirmar descarga',
                ),
              ),
            ],
          ),
        ),
      Expanded(
        child: _loadingFilteredInventory
            ? const Center(child: CircularProgressIndicator())
            : _inventoryError != null
            ? _message(Icons.error_outline, _inventoryError!)
            : !_inventorySearched
            ? _message(
                Icons.filter_alt_outlined,
                'Selecciona los filtros y pulsa Buscar para consultar artículos.',
              )
            : _filteredInventory.isEmpty
            ? _message(
                Icons.inventory_2_outlined,
                'Sin artículos para las jerarquías y filtros seleccionados.',
              )
            : SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 42,
                    horizontalMargin: 24,
                    headingRowHeight: 48,
                    dataRowMinHeight: 46,
                    dataRowMaxHeight: 52,
                    dividerThickness: 1,
                    columns: [
                      if (widget.tipo != null)
                        const DataColumn(label: Text('')),
                      const DataColumn(label: Text('Artículo')),
                      const DataColumn(label: Text('Descripción')),
                      const DataColumn(label: Text('Laboratorio')),
                      const DataColumn(
                        label: Text('Existencia disponible'),
                        numeric: true,
                      ),
                      const DataColumn(
                        label: Text('ARTICULOS DESCARGADOS'),
                        numeric: true,
                      ),
                    ],
                    rows: _filteredInventory.map((row) {
                      final quantity = row.quantity;
                      return DataRow(
                        cells: [
                          if (widget.tipo != null)
                            DataCell(
                              Checkbox(
                                value: _selectedArticles.contains(
                                  row.article.art,
                                ),
                                onChanged: quantity > 0
                                    ? (checked) {
                                        if (checked == true) {
                                          _configureArticleDownload(row);
                                        } else {
                                          setState(() {
                                            _selectedArticles.remove(
                                              row.article.art,
                                            );
                                            _downloadCollaborators.remove(
                                              row.article.art,
                                            );
                                            _downloadQuantities
                                                .remove(row.article.art)
                                                ?.dispose();
                                          });
                                        }
                                      }
                                    : null,
                              ),
                            ),
                          DataCell(Text(row.article.art)),
                          DataCell(
                            SizedBox(
                              width: 390,
                              child: Text(
                                row.article.des ?? '—',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(Text(row.laboratory)),
                          DataCell(
                            Text(
                              _quantity(quantity),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: quantity > 0
                                    ? colors.onSurface
                                    : colors.error,
                              ),
                            ),
                          ),
                          DataCell(Text(_quantity(row.downloaded))),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
      ),
    ],
  );

  Future<void> _confirmDownload() async {
    if (_selectedArticles.isEmpty) return;
    final articles = <Map<String, dynamic>>[];
    for (final row in _filteredInventory.where(
      (r) => _selectedArticles.contains(r.article.art),
    )) {
      final qty = double.tryParse(
        _downloadQuantities[row.article.art]?.text.trim() ?? '',
      );
      if (qty == null || qty <= 0 || qty > row.quantity) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'La cantidad de ${row.article.art} debe ser mayor a cero y no superar ${_quantity(row.quantity)}.',
            ),
          ),
        );
        return;
      }
      final collaborator = _downloadCollaborators[row.article.art];
      if (collaborator == null) return;
      articles.add({
        'art': row.article.art,
        'cantidad': qty,
        'colaboradorId': collaborator,
      });
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar descarga'),
        content: Text(
          'Se descontarán ${articles.length} artículo(s) del inventario para el colaborador seleccionado. ¿Continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descargar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _downloading = true);
    try {
      await _insumoHistorialApi.downloadWorkshopSupplies(
        sucursal: _appliedBranch.isEmpty ? _branch : _appliedBranch,
        tipo: widget.tipo ?? '',
        articulos: articles,
      );
      if (!mounted) return;
      setState(() {
        _selectedArticles.clear();
        _downloadCollaborators.clear();
        for (final controller in _downloadQuantities.values) {
          controller.dispose();
        }
        _downloadQuantities.clear();
      });
      await _applyInventoryFilters(_lastInventoryFilters);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Descarga registrada y existencias actualizadas.'),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo registrar la descarga: ${apiErrorMessage(error, fallback: 'Error al descargar el artículo.')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _configureArticleDownload(_InventoryRow row) async {
    if (_workshopCollaborators.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay colaboradores asignados a esta área.'),
        ),
      );
      return;
    }
    final art = row.article.art;
    final quantityController = TextEditingController(
      text: _downloadQuantities[art]?.text ?? '1',
    );
    var selectedCollaborator =
        _downloadCollaborators[art] ?? _selectedCollaborator;
    String? error;
    final configured = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text('Descargar ${row.article.art}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(row.article.des ?? ''),
              const SizedBox(height: 16),
              Text('Disponible: ${_quantity(row.quantity)}'),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Cantidad',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue:
                    _workshopCollaborators.any(
                      (c) => c.idopv == selectedCollaborator,
                    )
                    ? selectedCollaborator
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Colaborador asignado',
                ),
                items: _workshopCollaborators
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.idopv,
                        child: Text(
                          '${c.idopv} - ${c.nombre} ${c.apellidos}'.trim(),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    updateDialog(() => selectedCollaborator = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final amount = double.tryParse(quantityController.text.trim());
                if (amount == null || amount <= 0 || amount > row.quantity) {
                  updateDialog(
                    () => error =
                        'Ingresa una cantidad mayor a cero y hasta ${_quantity(row.quantity)}.',
                  );
                  return;
                }
                if (selectedCollaborator == null) {
                  updateDialog(
                    () => error = 'Selecciona el colaborador asignado.',
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Agregar'),
            ),
          ],
        ),
      ),
    );
    if (configured == true && mounted) {
      setState(() {
        _selectedArticles.add(art);
        _downloadQuantities.remove(art)?.dispose();
        _downloadQuantities[art] = TextEditingController(
          text: quantityController.text.trim(),
        );
        _downloadCollaborators[art] = selectedCollaborator!;
        _selectedCollaborator = selectedCollaborator;
      });
    }
    quantityController.dispose();
  }

  String _laboratoryLabel(DatArtModel article) {
    final fromClass = _laboratoriesByClass[article.clas];
    if (fromClass != null && fromClass.isNotEmpty) return fromClass;
    if (article.clas == 30201) return 'MAQUILADO';
    if (article.clas == 30202) return 'BISELADO';
    final depaLabel = _departmentLabel(article.depa);
    final label = _normalize(
      '$depaLabel ${article.tipo ?? ''} ${article.modelo ?? ''}',
    );
    if (label.contains('BISELADO')) return 'BISELADO';
    if (label.contains('MAQUILADO') || label.contains('MAQUILA')) {
      return 'MAQUILADO';
    }
    return '—';
  }

  String _departmentLabel(double? value) {
    if (value == null) return '—';
    final match = _allowedDepartments.where((item) => item.depa == value);
    if (match.isEmpty) return value.toString();
    final item = match.first;
    final code = value == value.toInt() ? value.toInt().toString() : '$value';
    return '$code - ${item.ddepa ?? ''}'.trim();
  }

  Widget _historyTab(ColorScheme colors) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Historial de descargas',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                key: ValueKey(_selectedHistoryCollaborator),
                initialValue: _selectedHistoryCollaborator,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Colaborador',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Todos los colaboradores'),
                  ),
                  ..._historyCollaborators.map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: _loadingHistory
                    ? null
                    : (value) => setState(
                        () => _selectedHistoryCollaborator = value ?? '',
                      ),
              ),
            ),
            _filterField(_historyArticleFilter, 'Artículo', 190),
            SizedBox(
              width: 150,
              child: TextField(
                controller: _historyFromFilter,
                decoration: const InputDecoration(
                  labelText: 'Desde',
                  suffixIcon: Icon(Icons.calendar_month_outlined),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                readOnly: true,
                onTap: () => _chooseHistoryDate(_historyFromFilter),
              ),
            ),
            SizedBox(
              width: 150,
              child: TextField(
                controller: _historyToFilter,
                decoration: const InputDecoration(
                  labelText: 'Hasta',
                  suffixIcon: Icon(Icons.calendar_month_outlined),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                readOnly: true,
                onTap: () => _chooseHistoryDate(_historyToFilter),
              ),
            ),
            FilledButton.icon(
              onPressed: _loadingHistory ? null : _applyHistoryFilters,
              icon: const Icon(Icons.search),
              label: const Text('Aplicar filtros'),
            ),
            OutlinedButton.icon(
              onPressed: _loadingHistory ? null : _clearHistoryFilters,
              icon: const Icon(Icons.refresh),
              label: const Text('Limpiar'),
            ),
          ],
        ),
      ),
      const Divider(height: 1),
      Expanded(
        child: _loadingHistory
            ? const Center(child: CircularProgressIndicator())
            : _historyError != null
            ? _message(
                Icons.error_outline,
                _historyError!,
                action: _loadInsumoHistory,
              )
            : _historyItems.isEmpty
            ? _message(
                Icons.history,
                'No hay descargas registradas para estos filtros.',
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.outlineVariant),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.table_rows_outlined,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Mostrando ${((_historyPage - 1) * _historyPageSize) + 1}'
                            '–${_historyPage * _historyPageSize < _historyTotal ? _historyPage * _historyPageSize : _historyTotal}'
                            ' de $_historyTotal',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(width: 18),
                          Text(
                            'Filas por página',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: colors.outlineVariant),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _historyPageSize,
                                isDense: true,
                                borderRadius: BorderRadius.circular(8),
                                items: const [25, 50, 100]
                                    .map(
                                      (size) => DropdownMenuItem<int>(
                                        value: size,
                                        child: Text('$size'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (size) {
                                  if (size != null) _setHistoryPageSize(size);
                                },
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton.outlined(
                            tooltip: 'Primera página',
                            visualDensity: VisualDensity.compact,
                            onPressed: _historyPage > 1
                                ? () => _setHistoryPage(1)
                                : null,
                            icon: const Icon(Icons.first_page),
                          ),
                          const SizedBox(width: 4),
                          IconButton.outlined(
                            tooltip: 'Página anterior',
                            visualDensity: VisualDensity.compact,
                            onPressed: _historyPage > 1
                                ? () => _setHistoryPage(_historyPage - 1)
                                : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'Página $_historyPage de $_historyPageCount',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton.outlined(
                            tooltip: 'Página siguiente',
                            visualDensity: VisualDensity.compact,
                            onPressed: _historyPage < _historyPageCount
                                ? () => _setHistoryPage(_historyPage + 1)
                                : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                          const SizedBox(width: 4),
                          IconButton.outlined(
                            tooltip: 'Última página',
                            visualDensity: VisualDensity.compact,
                            onPressed: _historyPage < _historyPageCount
                                ? () => _setHistoryPage(_historyPageCount)
                                : null,
                            icon: const Icon(Icons.last_page),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 32,
                          horizontalMargin: 18,
                          headingRowHeight: 46,
                          dataRowMinHeight: 44,
                          dataRowMaxHeight: 54,
                          columns: const [
                            DataColumn(label: Text('Fecha y hora')),
                            DataColumn(label: Text('Sucursal')),
                            DataColumn(label: Text('Laboratorio')),
                            DataColumn(label: Text('Artículo')),
                            DataColumn(label: Text('Descripción')),
                            DataColumn(label: Text('Cantidad'), numeric: true),
                            DataColumn(label: Text('Colaborador')),
                          ],
                          rows: _historyItems
                              .map(
                                (item) => DataRow(
                                  cells: [
                                    DataCell(Text(_dateTime(item.fecha))),
                                    DataCell(Text(item.sucursal)),
                                    DataCell(Text(item.laboratorio)),
                                    DataCell(Text(item.articulo)),
                                    DataCell(
                                      SizedBox(
                                        width: 280,
                                        child: Text(
                                          item.descripcion,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                    DataCell(Text(_quantity(item.cantidad))),
                                    DataCell(Text(item.colaborador)),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    ],
  );

  Widget _filterField(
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
    ),
  );

  Future<void> _chooseHistoryDate(TextEditingController controller) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    controller.text =
        '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
    setState(() {});
  }

  String _dateTime(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    return '${_date(local)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _headerValue(String label, String value) => RichText(
    text: TextSpan(
      style: Theme.of(context).textTheme.bodySmall,
      children: [
        TextSpan(
          text: '$label: ',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: value),
      ],
    ),
  );

  Widget _message(
    IconData icon,
    String message, {
    String? detail,
    VoidCallback? action,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          if (detail != null) ...[
            const SizedBox(height: 5),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (action != null)
            TextButton.icon(
              onPressed: action,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
        ],
      ),
    ),
  );

  String _quantity(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(3);

  String _date(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }
}

class _InventoryRow {
  const _InventoryRow({
    required this.article,
    required this.quantity,
    required this.laboratory,
    required this.downloaded,
  });

  final DatArtModel article;
  final double quantity;
  final String laboratory;
  final double downloaded;
}
