import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/excel_exporter.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'jrq_api.dart';

const _jrqPermissionQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAA_CAT',
  backendCode: 'jrq',
);

final jrqApiProvider = Provider<JrqApi>(
  (ref) => JrqApi(ref.read(dioProvider), front: 'DAT_JAA_CAT'),
);

class JrqPage extends ConsumerStatefulWidget {
  const JrqPage({super.key});

  @override
  ConsumerState<JrqPage> createState() => _JrqPageState();
}

class _JrqPageState extends ConsumerState<JrqPage> {
  late final Map<String, _JrqPanelState> _panels;
  String? _downloading;
  final Map<int, String> _selected = {};

  @override
  void initState() {
    super.initState();
    _panels = {
      for (var index = 0; index < jrqTables.length; index++)
        jrqTables[index].name: _JrqPanelState(
          jrqTables[index],
          expanded: index == 0,
        ),
    };
  }

  @override
  void dispose() {
    for (final panel in _panels.values) {
      panel.dispose();
    }
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load(_JrqPanelState panel, {int? page}) async {
    final request = ++panel.requestId;
    final index = jrqTables.indexOf(panel.table);
    final ancestors = _selected.keys.where((level) => level < index).toList()
      ..sort();
    final level = ancestors.isEmpty ? null : ancestors.last;
    setState(() {
      panel.loading = true;
      panel.error = null;
    });
    try {
      final result = await ref
          .read(jrqApiProvider)
          .fetchTable(
            panel.table,
            page: page ?? panel.result?.page ?? 1,
            search: panel.search.text.trim(),
            parent: panel.parent.text.trim(),
            ancestorLevel: level == null
                ? null
                : jrqTables[level].columns.first,
            ancestor: level == null ? null : _selected[level],
          );
      if (!mounted || request != panel.requestId) return;
      setState(() {
        panel.result = result;
        panel.loaded = true;
        panel.loading = false;
      });
    } catch (error) {
      if (!mounted || request != panel.requestId) return;
      setState(() {
        panel.error = apiErrorMessage(
          error,
          fallback: 'No se pudo cargar la jerarquía.',
        );
        panel.loading = false;
      });
    }
  }

  void _selectHierarchy(_JrqPanelState panel, Map<String, dynamic> item) {
    final index = jrqTables.indexOf(panel.table);
    if (index == jrqTables.length - 1) return;
    final key = _fieldText(item, panel.table.columns.first);
    setState(() {
      final deselect = _selected[index] == key;
      _selected.removeWhere((level, _) => level >= index);
      if (!deselect) _selected[index] = key;
      for (var i = index + 1; i < jrqTables.length; i++) {
        final child = _panels[jrqTables[i].name]!;
        child.parent.clear();
        child.result = null;
        child.loaded = false;
        child.error = null;
      }
    });
    for (var i = index + 1; i < jrqTables.length; i++) {
      _load(_panels[jrqTables[i].name]!, page: 1);
    }
  }

  Future<void> _download(String endpoint, String filename) async {
    if (_downloading != null) return;
    setState(() => _downloading = endpoint);
    try {
      final bytes = await ref.read(jrqApiProvider).download(endpoint);
      final saved = await getExcelExporter().save(bytes, filename);
      if (mounted) {
        _showSnack(
          saved ? 'Archivo descargado: $filename' : 'Descarga cancelada.',
        );
      }
    } catch (error) {
      _showSnack('No se pudo descargar: ${apiErrorMessage(error)}');
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  Future<void> _selectWorkbook(_JrqPanelState panel) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
      withData: true,
    );
    if (!mounted || picked == null || picked.files.isEmpty) return;
    final file = picked.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      _showSnack('No se pudieron leer los datos del archivo seleccionado.');
      return;
    }
    setState(() {
      panel.fileBytes = bytes;
      panel.filename = file.name;
      panel.preview = null;
      panel.error = null;
    });
  }

  Future<void> _preview(_JrqPanelState panel) async {
    final bytes = panel.fileBytes;
    final filename = panel.filename;
    if (bytes == null || filename == null || panel.uploading) return;
    setState(() {
      panel.uploading = true;
      panel.error = null;
      panel.preview = null;
    });
    try {
      final result = await ref
          .read(jrqApiProvider)
          .preview(table: panel.table, bytes: bytes, filename: filename);
      if (!mounted) return;
      setState(() {
        panel.preview = result;
        panel.uploading = false;
      });
      _showSnack('Previsualización lista: ${result.rows.length} fila(s).');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        panel.error = apiErrorMessage(
          error,
          fallback: 'No se pudo previsualizar el archivo.',
        );
        panel.uploading = false;
      });
    }
  }

  bool _canApply(
    JrqImportResult? preview,
    EffectiveFrontCrudPermission permission,
  ) {
    if (preview == null ||
        preview.aplicado ||
        preview.hasErrors ||
        preview.token == null) {
      return false;
    }
    var hasChanges = false;
    for (final row in preview.rows) {
      switch (_normalizeAction(row.accion)) {
        case 'alta':
          hasChanges = true;
          if (!permission.canCreate) return false;
        case 'actualizacion':
          hasChanges = true;
          if (!permission.canUpdate) return false;
        case 'sin_cambio':
          break;
        default:
          return false;
      }
    }
    return hasChanges;
  }

  String _normalizeAction(String action) =>
      action.trim().toLowerCase().replaceAll('ó', 'o');

  Future<void> _apply(
    _JrqPanelState panel,
    EffectiveFrontCrudPermission permission,
  ) async {
    final preview = panel.preview;
    final bytes = panel.fileBytes;
    final filename = panel.filename;
    final token = preview?.token;
    if (!_canApply(preview, permission) ||
        bytes == null ||
        filename == null ||
        token == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Aplicar ${panel.table.name}'),
        content: Text(
          'Se aplicará solo esta hoja. La transacción aborta si alguna fila tiene error. '
          'Registros ausentes del archivo no se eliminan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Aplicar hoja'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      panel.uploading = true;
      panel.error = null;
    });
    try {
      final result = await ref
          .read(jrqApiProvider)
          .apply(
            table: panel.table,
            bytes: bytes,
            filename: filename,
            token: token,
          );
      if (!mounted) return;
      setState(() {
        panel.preview = result;
        panel.uploading = false;
      });
      _showSnack(
        result.aplicado
            ? 'Hoja ${panel.table.name} aplicada. ${result.rows.length} resultado(s).'
            : 'La hoja no se aplicó. Revisa los resultados.',
      );
      if (result.aplicado) await _load(panel, page: panel.result?.page ?? 1);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        panel.error = apiErrorMessage(
          error,
          fallback: 'No se pudo aplicar la hoja.',
        );
        panel.uploading = false;
      });
    }
  }

  Future<void> _downloadResults(_JrqPanelState panel) async {
    final result = panel.preview;
    if (result == null) return;
    try {
      final workbook = xls.Excel.createExcel();
      final sheet = workbook['RESULTADOS'];
      const headers = ['FILA', 'CLAVE', 'ACCION', 'ANTES', 'DESPUES', 'ERROR'];
      sheet.appendRow(headers.map(_excelValue).toList());
      for (final row in result.rows) {
        sheet.appendRow([
          _excelValue(row.fila),
          _excelValue(row.clave),
          _excelValue(row.accion),
          _excelValue(_jsonText(row.antes)),
          _excelValue(_jsonText(row.despues)),
          _excelValue(row.error ?? ''),
        ]);
      }
      if (workbook.tables.containsKey('Sheet1')) {
        workbook.delete('Sheet1');
      }
      workbook.setDefaultSheet('RESULTADOS');
      final encoded = workbook.encode();
      if (encoded == null) {
        throw const FormatException('No se pudo crear el Excel.');
      }
      final filename = 'JRQ_${panel.table.name}_resultados.xlsx';
      final saved = await getExcelExporter().save(
        Uint8List.fromList(encoded),
        filename,
      );
      if (mounted) {
        _showSnack(
          saved ? 'Archivo descargado: $filename' : 'Descarga cancelada.',
        );
      }
    } catch (error) {
      _showSnack(
        'No se pudieron descargar resultados: ${apiErrorMessage(error)}',
      );
    }
  }

  xls.CellValue _excelValue(Object? value) {
    if (value == null) return xls.TextCellValue('');
    if (value is int) return xls.IntCellValue(value);
    if (value is double) return xls.DoubleCellValue(value);
    if (value is num) return xls.DoubleCellValue(value.toDouble());
    if (value is bool) return xls.BoolCellValue(value);
    return xls.TextCellValue(value.toString());
  }

  String _jsonText(Object? value) {
    if (value == null) return '';
    if (value is String) return value;
    try {
      return jsonEncode(value);
    } catch (_) {
      return value.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final permissionAsync = ref.watch(
      effectiveFrontCrudPermissionProvider(_jrqPermissionQuery),
    );
    final permission = permissionAsync.asData?.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jerarquías JRQ'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Importar Excel',
            icon: const Icon(Icons.upload_file),
            enabled: permission?.canRead == true,
            onSelected: (name) => _openImport(_panels[name]!),
            itemBuilder: (context) => [
              for (final table in jrqTables)
                PopupMenuItem(
                  value: table.name,
                  child: Text('${table.name} · ${table.label}'),
                ),
            ],
          ),
          IconButton(
            onPressed: permission?.canRead == true && _downloading == null
                ? () => _download('/jrq/exportar', 'JRQ_jerarquias.xlsx')
                : null,
            tooltip: 'Exportar seis hojas',
            icon: _downloading == '/jrq/exportar'
                ? const _SmallProgress()
                : const Icon(Icons.download),
          ),
          IconButton(
            onPressed: permission?.canRead == true && _downloading == null
                ? () => _download('/jrq/plantilla', 'JRQ_plantilla.xlsx')
                : null,
            tooltip: 'Descargar plantilla',
            icon: _downloading == '/jrq/plantilla'
                ? const _SmallProgress()
                : const Icon(Icons.table_view),
          ),
        ],
      ),
      body: permissionAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No se pudieron consultar permisos: ${apiErrorMessage(error)}',
            ),
          ),
        ),
        data: (permissions) => permissions.canRead
            ? _buildPanels(permissions)
            : const Center(
                child: Text(
                  'No tienes permiso de lectura para jerarquías JRQ.',
                ),
              ),
      ),
    );
  }

  Widget _buildPanels(EffectiveFrontCrudPermission permission) {
    final first = _panels[jrqTables.first.name]!;
    if (!first.loaded &&
        !first.loading &&
        first.error == null &&
        !first.loadScheduled) {
      first.loadScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        first.loadScheduled = false;
        if (mounted && permission.canRead) _load(first);
      });
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Cada panel consulta e importa una tabla por separado. '
              'La plantilla contiene encabezados y ejemplos en notas de celdas; '
              'los ejemplos no se importan automáticamente.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final department = _buildPanel(first, permission);
            final others = Column(
              children: [
                for (final table in jrqTables.skip(1))
                  _buildPanel(_panels[table.name]!, permission),
              ],
            );
            if (constraints.maxWidth < 800) {
              return Column(children: [department, others]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: constraints.maxWidth * .30, child: department),
                Expanded(child: others),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildPanel(
    _JrqPanelState panel,
    EffectiveFrontCrudPermission permission,
  ) {
    final result = panel.result;
    final isDepartment = panel.table.name == 'JRQ_DEPA';
    final content = <Widget>[
      _buildFilters(panel),
      if (panel.error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _ErrorBanner(message: panel.error!),
        ),
      if (panel.loading && result == null)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (result != null)
        _buildTable(panel, result),
    ];
    if (isDepartment) {
      return Card(
        key: PageStorageKey<String>('jrq-${panel.table.name}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                title: Text('${panel.table.name} · ${panel.table.label}'),
                subtitle: Text(
                  result == null
                      ? 'Cargando…'
                      : '${result.total} registro(s) · página ${result.page}',
                ),
              ),
              ...content,
            ],
          ),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey<String>('jrq-${panel.table.name}'),
        initiallyExpanded: panel.expanded,
        onExpansionChanged: (expanded) {
          setState(() => panel.expanded = expanded);
          if (expanded && !panel.loaded) _load(panel);
        },
        title: Text('${panel.table.name} · ${panel.table.label}'),
        subtitle: Text(
          panel.loading
              ? 'Cargando…'
              : panel.error != null
              ? 'Error al consultar'
              : result == null
              ? 'Abrir para consultar'
              : '${result.total} registro(s) · página ${result.page}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        children: content,
      ),
    );
  }

  Widget _buildFilters(_JrqPanelState panel) {
    final table = panel.table;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 250,
            child: TextField(
              key: PageStorageKey<String>('jrq-search-${table.name}'),
              controller: panel.search,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Buscar clave o descripción',
                border: OutlineInputBorder(),
                isDense: true,
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (_) => _load(panel, page: 1),
            ),
          ),
          if (table.parentColumn != null)
            SizedBox(
              width: 180,
              child: TextField(
                key: PageStorageKey<String>('jrq-parent-${table.name}'),
                controller: panel.parent,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Filtrar ${table.parentColumn}',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  prefixIcon: const Icon(Icons.account_tree),
                ),
                onSubmitted: (_) => _load(panel, page: 1),
              ),
            ),
          OutlinedButton.icon(
            onPressed: panel.loading ? null : () => _load(panel, page: 1),
            icon: const Icon(Icons.search),
            label: const Text('Buscar'),
          ),
          TextButton.icon(
            onPressed: panel.loading
                ? null
                : () {
                    panel.search.clear();
                    panel.parent.clear();
                    _load(panel, page: 1);
                  },
            icon: const Icon(Icons.clear),
            label: const Text('Limpiar filtros'),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(_JrqPanelState panel, JrqPageResult result) {
    final lastPage = result.total == 0
        ? 1
        : ((result.total - 1) ~/ result.pageSize) + 1;
    final firstRow = result.total == 0
        ? 0
        : ((result.page - 1) * result.pageSize) + 1;
    final lastRow = (result.page * result.pageSize).clamp(0, result.total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: Text('Sin registros para los filtros seleccionados.'),
            ),
          )
        else
          SingleChildScrollView(
            key: PageStorageKey<String>('jrq-table-${panel.table.name}'),
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                for (final column in panel.table.columns)
                  DataColumn(label: Text(column)),
              ],
              rows: [
                for (final item in result.items)
                  DataRow(
                    selected:
                        _selected[jrqTables.indexOf(panel.table)] ==
                        _fieldText(item, panel.table.columns.first),
                    onSelectChanged:
                        jrqTables.indexOf(panel.table) == jrqTables.length - 1
                        ? null
                        : (_) => _selectHierarchy(panel, item),
                    cells: [
                      for (final column in panel.table.columns)
                        DataCell(Text(_fieldText(item, column))),
                    ],
                  ),
              ],
            ),
          ),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('$firstRow–$lastRow de ${result.total}'),
            IconButton(
              tooltip: 'Primera página',
              onPressed: panel.loading || result.page <= 1
                  ? null
                  : () => _load(panel, page: 1),
              icon: const Icon(Icons.first_page),
            ),
            IconButton(
              tooltip: 'Página anterior',
              onPressed: panel.loading || result.page <= 1
                  ? null
                  : () => _load(panel, page: result.page - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            Text('${result.page} / $lastPage'),
            IconButton(
              tooltip: 'Página siguiente',
              onPressed: panel.loading || result.page >= lastPage
                  ? null
                  : () => _load(panel, page: result.page + 1),
              icon: const Icon(Icons.chevron_right),
            ),
            IconButton(
              tooltip: 'Última página',
              onPressed: panel.loading || result.page >= lastPage
                  ? null
                  : () => _load(panel, page: lastPage),
              icon: const Icon(Icons.last_page),
            ),
            if (panel.loading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: _SmallProgress(),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openImport(_JrqPanelState panel) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, ref, _) {
          final permission =
              ref
                  .watch(
                    effectiveFrontCrudPermissionProvider(_jrqPermissionQuery),
                  )
                  .asData
                  ?.value ??
              const EffectiveFrontCrudPermission();
          return StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
              title: Text('Importar ${panel.table.name}'),
              content: SizedBox(
                width: 900,
                child: SingleChildScrollView(
                  child: _buildImport(panel, permission, () {
                    if (dialogContext.mounted) refresh(() {});
                  }),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildImport(
    _JrqPanelState panel,
    EffectiveFrontCrudPermission permission,
    VoidCallback refresh,
  ) {
    final preview = panel.preview;
    final canRead = permission.canRead;
    final canWrite = permission.canCreate || permission.canUpdate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Importación de ${panel.table.name}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Se procesa solo esta tabla. Un error bloquea toda su transacción; '
          'las demás hojas y los registros ausentes quedan fuera.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (panel.error != null) _ErrorBanner(message: panel.error!),
        if (!canRead)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Sin permiso de lectura para previsualizar.'),
          )
        else ...[
          const SizedBox(height: 8),
          if (!canWrite)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Puedes previsualizar. Aplicar altas requiere C y aplicar cambios requiere U.',
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: panel.uploading
                    ? null
                    : () async {
                        await _selectWorkbook(panel);
                        refresh();
                      },
                icon: const Icon(Icons.attach_file),
                label: const Text('Seleccionar Excel'),
              ),
              if (panel.filename != null)
                SizedBox(
                  width: 260,
                  child: Text(panel.filename!, overflow: TextOverflow.ellipsis),
                ),
              FilledButton.tonalIcon(
                onPressed: panel.fileBytes == null || panel.uploading
                    ? null
                    : () async {
                        final operation = _preview(panel);
                        refresh();
                        await operation;
                        refresh();
                      },
                icon: panel.uploading
                    ? const _SmallProgress()
                    : const Icon(Icons.preview),
                label: Text(panel.uploading ? 'Procesando…' : 'Previsualizar'),
              ),
              if (preview != null)
                OutlinedButton.icon(
                  onPressed: () => _downloadResults(panel),
                  icon: const Icon(Icons.download),
                  label: const Text('Descargar resultados'),
                ),
              if (preview != null && !preview.aplicado)
                FilledButton.icon(
                  onPressed: !panel.uploading && _canApply(preview, permission)
                      ? () async {
                          final operation = _apply(panel, permission);
                          await operation;
                          refresh();
                        }
                      : null,
                  icon: const Icon(Icons.publish),
                  label: const Text('Aplicar hoja'),
                ),
            ],
          ),
          if (preview != null) _buildPreview(preview),
        ],
      ],
    );
  }

  Widget _buildPreview(JrqImportResult preview) {
    final errors = preview.rows.where((row) => row.hasError).length;
    final creates = preview.rows
        .where((row) => _normalizeAction(row.accion) == 'alta')
        .length;
    final updates = preview.rows
        .where((row) => _normalizeAction(row.accion) == 'actualizacion')
        .length;
    final unchanged = preview.rows
        .where((row) => _normalizeAction(row.accion) == 'sin_cambio')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Chip(label: Text('${preview.rows.length} filas')),
            Chip(label: Text('$creates altas')),
            Chip(label: Text('$updates actualizaciones')),
            Chip(label: Text('$unchanged sin cambio')),
            Chip(
              label: Text('$errors errores'),
              backgroundColor: errors > 0
                  ? Theme.of(context).colorScheme.errorContainer
                  : null,
            ),
            if (preview.aplicado) const Chip(label: Text('Aplicado')),
          ],
        ),
        if (errors > 0)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'La hoja no puede aplicarse mientras exista algún error.',
            ),
          ),
        if (preview.rows.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Fila')),
                    DataColumn(label: Text('Clave')),
                    DataColumn(label: Text('Acción')),
                    DataColumn(label: Text('Antes')),
                    DataColumn(label: Text('Después')),
                    DataColumn(label: Text('Error')),
                  ],
                  rows: [
                    for (final row in preview.rows)
                      DataRow(
                        color: row.hasError
                            ? WidgetStatePropertyAll(
                                Theme.of(context).colorScheme.errorContainer
                                    .withValues(alpha: .45),
                              )
                            : null,
                        cells: [
                          DataCell(Text('${row.fila}')),
                          DataCell(_PreviewCell(_displayValue(row.clave))),
                          DataCell(Text(row.accion)),
                          DataCell(_PreviewCell(_jsonText(row.antes))),
                          DataCell(_PreviewCell(_jsonText(row.despues))),
                          DataCell(_PreviewCell(row.error ?? '')),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _fieldText(Map<String, dynamic> row, String column) {
    if (row.containsKey(column)) return _displayValue(row[column]);
    final match = row.entries.where(
      (entry) => entry.key.toUpperCase() == column,
    );
    return match.isEmpty ? '' : _displayValue(match.first.value);
  }

  String _displayValue(Object? value) => value?.toString() ?? '';
}

class _JrqPanelState {
  _JrqPanelState(this.table, {required this.expanded});

  final JrqTableDefinition table;
  final TextEditingController search = TextEditingController();
  final TextEditingController parent = TextEditingController();
  bool expanded;
  bool loaded = false;
  bool loading = false;
  bool uploading = false;
  bool loadScheduled = false;
  int requestId = 0;
  String? error;
  JrqPageResult? result;
  Uint8List? fileBytes;
  String? filename;
  JrqImportResult? preview;

  void dispose() {
    search.dispose();
    parent.dispose();
  }
}

class _PreviewCell extends StatelessWidget {
  const _PreviewCell(this.value);

  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 180,
    child: Tooltip(
      message: value,
      child: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(message),
  );
}

class _SmallProgress extends StatelessWidget {
  const _SmallProgress();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 18,
    height: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
