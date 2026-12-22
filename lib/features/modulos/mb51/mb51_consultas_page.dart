import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_models.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_providers.dart';

import 'mb51_models.dart';
import 'mb51_providers.dart';

class Mb51ConsultasPage extends ConsumerStatefulWidget {
  const Mb51ConsultasPage({super.key});

  @override
  ConsumerState<Mb51ConsultasPage> createState() => _Mb51ConsultasPageState();
}

class _Mb51ConsultasPageState extends ConsumerState<Mb51ConsultasPage> {
  final _artCtrl = TextEditingController();
  final _docCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _txtCtrl = TextEditingController();

  DateTimeRange? _docRange;
  DateTimeRange? _contRange;
  bool _syncingArt = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resetFilters(notify: false, clearAppState: true);
    });
  }

  @override
  void dispose() {
    _artCtrl.dispose();
    _docCtrl.dispose();
    _userCtrl.dispose();
    _txtCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDocRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _docRange,
    );
    if (!mounted) return;
    if (range != null) {
      setState(() => _docRange = range);
    }
  }

  Future<void> _pickContRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _contRange,
    );
    if (!mounted) return;
    if (range != null) {
      setState(() => _contRange = range);
    }
  }

  void _clearFilters() {
    _resetFilters();
  }

  void _buscar() {
    final sucursalesAsync = ref.read(mb51SucursalesProvider);
    final sucursales = sucursalesAsync.asData?.value ?? const <SucursalModel>[];
    final allowedSucs = _sucursalCodes(sucursales);
    final selectedSucs = _normalizeList(ref.read(mb51SelectedSucsProvider))
        .where(allowedSucs.contains)
        .toList();
    if (!sucursalesAsync.hasValue ||
        sucursalesAsync.isLoading ||
        sucursalesAsync.hasError) {
      _showSnack('No se pudieron confirmar sucursales autorizadas.');
      return;
    }
    if (selectedSucs.isEmpty) {
      _showSnack('Selecciona al menos una sucursal autorizada.');
      return;
    }
    final selectedArts = _normalizeList(ref.read(mb51SelectedArtsProvider));
    final selectedAlmacenes = _normalizeList(ref.read(mb51SelectedAlmacenesProvider));
    final selectedClsms = _normalizeNumList(ref.read(mb51SelectedClsmsProvider));

    final artSingle = selectedArts.length == 1 ? selectedArts.first : _norm(_artCtrl.text);
    final artsList = selectedArts.length > 1 ? selectedArts : null;
    final sucSingle = selectedSucs.length == 1 ? selectedSucs.first : null;
    final sucsList = selectedSucs.length > 1 ? selectedSucs : null;
    final almacenSingle = selectedAlmacenes.length == 1 ? selectedAlmacenes.first : null;
    final almacenesList = selectedAlmacenes.length > 1 ? selectedAlmacenes : null;
    final clsmSingle = selectedClsms.length == 1 ? selectedClsms.first : null;
    final clsmsList = selectedClsms.length > 1 ? selectedClsms : null;

    final filtros = Mb51Filtros(
      fechaDocDesde: _docRange?.start,
      fechaDocHasta: _docRange?.end,
      fechaContDesde: _contRange?.start,
      fechaContHasta: _contRange?.end,
      art: artSingle,
      arts: artsList,
      docp: _norm(_docCtrl.text),
      almacen: almacenSingle,
      almacenes: almacenesList,
      suc: sucSingle,
      sucs: sucsList,
      clsm: clsmSingle,
      clsms: clsmsList,
      user: _norm(_userCtrl.text),
      txt: _norm(_txtCtrl.text),
    );

    ref.read(mb51FiltrosProvider.notifier).state = filtros;

    if (!mounted) return;
    context.go('/mb51/resultados', extra: filtros.toJson());
  }

  String? _norm(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String _fmtRange(DateTimeRange? range) {
    if (range == null) return 'Sin rango';
    final start = _fmtDate(range.start);
    final end = _fmtDate(range.end);
    return '$start - $end';
  }

  String _fmtDate(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$d/$m/$y';
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Color _multiIconColor(BuildContext context, int count, {bool enabled = true}) {
    if (!enabled) return Theme.of(context).disabledColor;
    return count > 1 ? Colors.orange : Theme.of(context).colorScheme.primary;
  }

  String _sucLabel(SucursalModel s) {
    final desc = (s.desc ?? '').trim();
    return desc.isEmpty ? s.suc : '${s.suc} - $desc';
  }

  void _resetFilters({bool notify = true, bool clearAppState = true}) {
    if (notify) {
      setState(() {
        _docRange = null;
        _contRange = null;
      });
    } else {
      _docRange = null;
      _contRange = null;
    }
    _artCtrl.clear();
    _docCtrl.clear();
    _userCtrl.clear();
    _txtCtrl.clear();
    if (clearAppState) {
      ref.read(mb51SelectedSucsProvider.notifier).state = const [];
      ref.read(mb51SelectedArtsProvider.notifier).state = const [];
      ref.read(mb51SelectedAlmacenesProvider.notifier).state = const [];
      ref.read(mb51SelectedClsmsProvider.notifier).state = const [];
      ref.read(mb51FiltrosProvider.notifier).state = const Mb51Filtros();
    }
  }

  List<String> _sucursalCodes(List<SucursalModel> sucursales) {
    final codes = <String>[];
    for (final sucursal in sucursales) {
      final code = sucursal.suc.trim();
      if (code.isNotEmpty && !codes.contains(code)) {
        codes.add(code);
      }
    }
    return codes;
  }

  List<String> _normalizeList(List<String> list) {
    final values = list.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return values;
  }

  List<double> _normalizeNumList(List<double> list) {
    final values = list.where((e) => e.isFinite).toList();
    return values;
  }

  Future<void> _openMultiSelectDialog<T>({
    required String title,
    required List<_MultiOption<T>> options,
    required List<T> selected,
    required ValueChanged<List<T>> onApply,
  }) async {
    final result = await showDialog<List<T>>(
      context: context,
      builder: (context) {
        var query = '';
        final selectedSet = <T>{...selected};
        final dialogWidth = MediaQuery.of(context).size.width * 0.9;
        final dialogHeight = MediaQuery.of(context).size.height * 0.7;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            final filtered = options.where((opt) {
              if (query.trim().isEmpty) return true;
              final q = query.toLowerCase();
              final label = opt.label.toLowerCase();
              final value = opt.value.toString().toLowerCase();
              return label.contains(q) || value.contains(q);
            }).toList();

            return AlertDialog(
              title: Text(title),
              content: SizedBox(
                width: dialogWidth > 560 ? 560 : dialogWidth,
                height: dialogHeight,
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Buscar',
                        border: OutlineInputBorder(),
                        isDense: true,
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (value) => setDialogState(() => query = value),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(child: Text('Sin opciones'))
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final opt = filtered[index];
                                final checked = selectedSet.contains(opt.value);
                                return CheckboxListTile(
                                  value: checked,
                                  controlAffinity: ListTileControlAffinity.leading,
                                  title: Text(opt.label),
                                  onChanged: (value) {
                                    setDialogState(() {
                                      if (value == true) {
                                        selectedSet.add(opt.value);
                                      } else {
                                        selectedSet.remove(opt.value);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, <T>[]),
                  child: const Text('Limpiar'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, selectedSet.toList()),
                  child: const Text('Aplicar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) return;
    if (result != null) {
      onApply(result);
    }
  }

  Future<void> _openArtSearchDialog({
    required List<String> selected,
    required ValueChanged<List<String>> onApply,
  }) async {
    final api = ref.read(datArtConsumerApiProvider('DAT_JAA_MB51'));
    final searchCtrl = TextEditingController();
    final sphCtrl = TextEditingController();
    final cylCtrl = TextEditingController();
    final adicCtrl = TextEditingController();
    double? selectedDepa;
    double? selectedSubd;
    double? selectedClas;
    double? selectedScla;
    double? selectedScla2;

    double? parseDouble(String text) {
      final trimmed = text.trim();
      if (trimmed.isEmpty) return null;
      final normalized = trimmed.replaceAll(',', '.');
      return double.tryParse(normalized);
    }

    bool invalidNumber(String raw, double? parsed) =>
        raw.trim().isNotEmpty && parsed == null;

    String formatNumber(double value) {
      final intValue = value.toInt();
      if (value == intValue) return intValue.toString();
      return value.toString();
    }

    String formatOption(double value, String? description) {
      final id = formatNumber(value);
      final desc = (description ?? '').trim();
      if (desc.isEmpty) return id;
      return '$id - $desc';
    }

    void clearFilters(StateSetter setDialogState) {
      setDialogState(() {
        searchCtrl.clear();
        selectedDepa = null;
        selectedSubd = null;
        selectedClas = null;
        selectedScla = null;
        selectedScla2 = null;
        sphCtrl.clear();
        cylCtrl.clear();
        adicCtrl.clear();
      });
    }

    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) {
        final selectedSet = <String>{...selected};
        var loading = false;
        var items = <DatArtModel>[];

        Future<void> runSearch(StateSetter setDialogState) async {
          final query = searchCtrl.text.trim();
          final hasFilters =
              selectedDepa != null ||
              selectedSubd != null ||
              selectedClas != null ||
              selectedScla != null ||
              selectedScla2 != null ||
              sphCtrl.text.trim().isNotEmpty ||
              cylCtrl.text.trim().isNotEmpty ||
              adicCtrl.text.trim().isNotEmpty;
          if (query.isEmpty && !hasFilters) return;
          final sph = parseDouble(sphCtrl.text);
          final cyl = parseDouble(cylCtrl.text);
          final adic = parseDouble(adicCtrl.text);
          if (invalidNumber(sphCtrl.text, sph) ||
              invalidNumber(cylCtrl.text, cyl) ||
              invalidNumber(adicCtrl.text, adic)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Revisa los campos numéricos.')),
            );
            return;
          }
          setDialogState(() => loading = true);
          try {
            final futures = <Future<List<DatArtModel>>>[];
            if (query.isNotEmpty) {
              futures.add(
                api.fetchArticulos(
                  art: query,
                  depa: selectedDepa,
                  subd: selectedSubd,
                  clas: selectedClas,
                  scla: selectedScla,
                  scla2: selectedScla2,
                  sph: sph,
                  cyl: cyl,
                  adic: adic,
                  page: 1,
                  limit: 50,
                  view: 'lite',
                ),
              );
              futures.add(
                api.fetchArticulos(
                  upc: query,
                  depa: selectedDepa,
                  subd: selectedSubd,
                  clas: selectedClas,
                  scla: selectedScla,
                  scla2: selectedScla2,
                  sph: sph,
                  cyl: cyl,
                  adic: adic,
                  page: 1,
                  limit: 50,
                  view: 'lite',
                ),
              );
              futures.add(
                api.fetchArticulos(
                  des: query,
                  depa: selectedDepa,
                  subd: selectedSubd,
                  clas: selectedClas,
                  scla: selectedScla,
                  scla2: selectedScla2,
                  sph: sph,
                  cyl: cyl,
                  adic: adic,
                  page: 1,
                  limit: 50,
                  view: 'lite',
                ),
              );
            } else {
              futures.add(
                api.fetchArticulos(
                  depa: selectedDepa,
                  subd: selectedSubd,
                  clas: selectedClas,
                  scla: selectedScla,
                  scla2: selectedScla2,
                  sph: sph,
                  cyl: cyl,
                  adic: adic,
                  page: 1,
                  limit: 50,
                  view: 'lite',
                ),
              );
            }
            final results = await Future.wait(futures);
            final merged = <String, DatArtModel>{};
            for (final list in results) {
              for (final item in list) {
                final art = item.art.trim();
                if (art.isEmpty) continue;
                final existing = merged[art];
                if (existing == null) {
                  merged[art] = item;
                  continue;
                }
                final existingDes = (existing.des ?? '').trim();
                final newDes = (item.des ?? '').trim();
                final existingUpc = existing.upc.trim();
                final newUpc = item.upc.trim();
                if (existingDes.isEmpty && newDes.isNotEmpty) {
                  merged[art] = item;
                } else if (existingUpc.isEmpty && newUpc.isNotEmpty) {
                  merged[art] = item;
                }
              }
            }
            final list = merged.values.toList()
              ..sort((a, b) => a.art.toLowerCase().compareTo(b.art.toLowerCase()));
            setDialogState(() => items = list);
          } catch (_) {
            setDialogState(() => items = []);
          } finally {
            setDialogState(() => loading = false);
          }
        }

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Seleccionar artículos'),
              content: Consumer(
                builder: (context, ref, _) {
                  final depaAsync = ref.watch(jrqDepaListProvider('DAT_JAA_MB51'));
                  final subdAsync = ref.watch(jrqSubdListProvider(('DAT_JAA_MB51', selectedDepa)));
                  final clasAsync = ref.watch(jrqClasListProvider(('DAT_JAA_MB51', selectedSubd)));
                  final sclaAsync = ref.watch(jrqSclaListProvider(('DAT_JAA_MB51', selectedClas)));
                  final scla2Async = ref.watch(jrqScla2ListProvider(('DAT_JAA_MB51', selectedScla)));

                  Widget buildDropdown<T>({
                    required String label,
                    required double? value,
                    required bool enabled,
                    required AsyncValue<List<T>> asyncItems,
                    required double Function(T) itemValue,
                    required String Function(T) itemLabel,
                    required ValueChanged<double?> onChanged,
                  }) {
                    final items = asyncItems.asData?.value ?? <T>[];
                    final hasValue =
                        value != null && items.any((e) => itemValue(e) == value);
                    final effectiveValue = hasValue ? value : null;
                    return SizedBox(
                      width: 90,
                      child: DropdownButtonFormField<double>(
                        key: ValueKey<double?>(effectiveValue),
                        initialValue: effectiveValue,
                        isExpanded: true,
                        iconSize: 16,
                        onChanged: enabled && !asyncItems.isLoading ? onChanged : null,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        ).copyWith(labelText: label),
                        items: items
                            .map(
                              (item) => DropdownMenuItem<double>(
                                value: itemValue(item),
                                child: Text(
                                  itemLabel(item),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    );
                  }

                  Widget buildNumberField(
                    String label,
                    TextEditingController controller,
                  ) {
                    return SizedBox(
                      width: 90,
                      child: TextField(
                        controller: controller,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9,.-]')),
                        ],
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        ).copyWith(labelText: label),
                        style: const TextStyle(fontSize: 11),
                      ),
                    );
                  }

                  return SizedBox(
                    width: 560,
                    height: 520,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: searchCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Buscar ART / UPC / DES',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                  prefixIcon: Icon(Icons.search),
                                ),
                                onSubmitted: (_) => runSearch(setDialogState),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: loading ? null : () => runSearch(setDialogState),
                              child: const Text('Buscar'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () {
                                final value = searchCtrl.text.trim();
                                if (value.isEmpty) return;
                                setDialogState(() => selectedSet.add(value));
                              },
                              child: const Text('Agregar'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            buildDropdown<JrqDepaModel>(
                              label: 'DEPA',
                              value: selectedDepa,
                              enabled: true,
                              asyncItems: depaAsync,
                              itemValue: (item) => item.depa,
                              itemLabel: (item) => formatOption(item.depa, item.ddepa),
                              onChanged: (value) => setDialogState(() {
                                selectedDepa = value;
                                selectedSubd = null;
                                selectedClas = null;
                                selectedScla = null;
                                selectedScla2 = null;
                              }),
                            ),
                            buildDropdown<JrqSubdModel>(
                              label: 'SUBD',
                              value: selectedSubd,
                              enabled: selectedDepa != null,
                              asyncItems: subdAsync,
                              itemValue: (item) => item.subd,
                              itemLabel: (item) => formatOption(item.subd, item.dsubd),
                              onChanged: (value) => setDialogState(() {
                                selectedSubd = value;
                                selectedClas = null;
                                selectedScla = null;
                                selectedScla2 = null;
                              }),
                            ),
                            buildDropdown<JrqClasModel>(
                              label: 'CLAS',
                              value: selectedClas,
                              enabled: selectedSubd != null,
                              asyncItems: clasAsync,
                              itemValue: (item) => item.clas,
                              itemLabel: (item) => formatOption(item.clas, item.dclas),
                              onChanged: (value) => setDialogState(() {
                                selectedClas = value;
                                selectedScla = null;
                                selectedScla2 = null;
                              }),
                            ),
                            buildDropdown<JrqSclaModel>(
                              label: 'SCLA',
                              value: selectedScla,
                              enabled: selectedClas != null,
                              asyncItems: sclaAsync,
                              itemValue: (item) => item.scla,
                              itemLabel: (item) => formatOption(item.scla, item.dscla),
                              onChanged: (value) => setDialogState(() {
                                selectedScla = value;
                                selectedScla2 = null;
                              }),
                            ),
                            buildDropdown<JrqScla2Model>(
                              label: 'SCLA2',
                              value: selectedScla2,
                              enabled: selectedScla != null,
                              asyncItems: scla2Async,
                              itemValue: (item) => item.scla2,
                              itemLabel: (item) => formatOption(item.scla2, item.dscla2),
                              onChanged: (value) => setDialogState(() {
                                selectedScla2 = value;
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            buildNumberField('SPH', sphCtrl),
                            buildNumberField('CYL', cylCtrl),
                            buildNumberField('ADIC', adicCtrl),
                            TextButton.icon(
                              onPressed: () => clearFilters(setDialogState),
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Limpiar filtros'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (loading) const LinearProgressIndicator(),
                        const SizedBox(height: 8),
                        Expanded(
                          child: items.isEmpty
                              ? const Center(child: Text('Sin resultados'))
                              : ListView.builder(
                                  itemCount: items.length,
                                  itemBuilder: (context, index) {
                                    final item = items[index];
                                    final art = item.art.trim();
                                    if (art.isEmpty) return const SizedBox.shrink();
                                    final upc = item.upc.trim();
                                    final des = (item.des ?? '').trim();
                                    final parts = <String>[art];
                                    if (upc.isNotEmpty) parts.add(upc);
                                    if (des.isNotEmpty) parts.add(des);
                                    final label = parts.join(' - ');
                                    final checked = selectedSet.contains(art);
                                    return CheckboxListTile(
                                      value: checked,
                                      controlAffinity: ListTileControlAffinity.leading,
                                      title: Text(label),
                                      secondary: IconButton(
                                        tooltip: 'Agregar ART',
                                        onPressed: () =>
                                            setDialogState(() => selectedSet.add(art)),
                                        icon: Icon(
                                          Icons.add_circle,
                                          color: checked ? Colors.green : null,
                                        ),
                                      ),
                                      onChanged: (value) {
                                        setDialogState(() {
                                          if (value == true) {
                                            selectedSet.add(art);
                                          } else {
                                            selectedSet.remove(art);
                                          }
                                        });
                                      },
                                    );
                                  },
                                ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'ART seleccionados (${selectedSet.length})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 64,
                          child: selectedSet.isEmpty
                              ? const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text('Sin artículos seleccionados'),
                                )
                              : SingleChildScrollView(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: (selectedSet.toList()..sort())
                                        .map(
                                          (art) => InputChip(
                                            label: Text(art),
                                            onDeleted: () => setDialogState(
                                              () => selectedSet.remove(art),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, <String>[]),
                  child: const Text('Limpiar'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, selectedSet.toList()),
                  child: const Text('Aplicar'),
                ),
              ],
            );
          },
        );
      },
    );
    searchCtrl.dispose();
    sphCtrl.dispose();
    cylCtrl.dispose();
    adicCtrl.dispose();
    if (!mounted) return;
    if (result != null) {
      onApply(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (previous == null ||
          (previous.isAuthenticated == next.isAuthenticated &&
              previous.userId == next.userId)) {
        return;
      }
      _resetFilters();
      ref.invalidate(mb51SucursalesProvider);
    });

    ref.listen<AsyncValue<List<DatAlmacenModel>>>(almacenCatalogProvider, (prev, next) {
      if (next.hasError && !(prev?.hasError ?? false)) {
        _showSnack('Error almacenes: ${apiErrorMessage(next.error!)}');
      }
    });
    ref.listen<AsyncValue<List<DatCmovModel>>>(cmovCatalogProvider, (prev, next) {
      if (next.hasError && !(prev?.hasError ?? false)) {
        _showSnack('Error clases: ${apiErrorMessage(next.error!)}');
      }
    });
    ref.listen<AsyncValue<List<SucursalModel>>>(mb51SucursalesProvider, (prev, next) {
      if (next.hasError && !(prev?.hasError ?? false)) {
        _showSnack('Error sucursales: ${apiErrorMessage(next.error!)}');
      }
    });
    ref.listen<List<String>>(mb51SelectedArtsProvider, (prev, next) {
      final nextText = next.isNotEmpty ? next.first : '';
      if (_artCtrl.text != nextText) {
        _syncingArt = true;
        _artCtrl.text = nextText;
        _artCtrl.selection = TextSelection.fromPosition(TextPosition(offset: _artCtrl.text.length));
        _syncingArt = false;
      }
    });

    final almacenesAsync = ref.watch(almacenCatalogProvider);
    final cmovAsync = ref.watch(cmovCatalogProvider);
    final sucursalesAsync = ref.watch(mb51SucursalesProvider);
    final selectedSucs = ref.watch(mb51SelectedSucsProvider);
    final selectedArts = ref.watch(mb51SelectedArtsProvider);
    final selectedAlmacenes = ref.watch(mb51SelectedAlmacenesProvider);
    final selectedClsms = ref.watch(mb51SelectedClsmsProvider);

    final almacenes = almacenesAsync.asData?.value ?? const <DatAlmacenModel>[];
    final cmov = cmovAsync.asData?.value ?? const <DatCmovModel>[];
    final sucursales = sucursalesAsync.asData?.value ?? const <SucursalModel>[];

    final sucCodes = _sucursalCodes(sucursales);
    final selectedAuthorizedSucs = selectedSucs.where(sucCodes.contains).toList();
    final allSucsSelected = sucCodes.isNotEmpty &&
        selectedAuthorizedSucs.length == sucCodes.length &&
        sucCodes.every(selectedAuthorizedSucs.contains);
    final sucSelected = selectedAuthorizedSucs.isEmpty ||
            (selectedAuthorizedSucs.length > 1 && !allSucsSelected)
        ? ''
        : allSucsSelected
            ? null
            : selectedAuthorizedSucs.first;
    final almacenSelected = selectedAlmacenes.isNotEmpty ? selectedAlmacenes.first : null;
    final clsmSelected = selectedClsms.isNotEmpty ? selectedClsms.first : null;

    final almacenValue = almacenes.any((a) => a.almacen == almacenSelected) ? almacenSelected : null;
    final clsmValue = cmov.any((c) => c.clsm == clsmSelected) ? clsmSelected : null;
    final sucValue = sucSelected;

    final almacenHelper = almacenesAsync.isLoading
        ? 'Cargando almacenes...'
        : almacenesAsync.hasError
            ? 'Error al cargar almacenes'
            : null;

    final cmovHelper = cmovAsync.isLoading
        ? 'Cargando clases...'
        : cmovAsync.hasError
            ? 'Error al cargar clases'
            : null;
    final sucHelper = sucursalesAsync.isLoading
        ? 'Cargando sucursales...'
        : sucursalesAsync.hasError
            ? 'Error al cargar sucursales'
            : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MB51 - Criterios'),
        actions: [
          IconButton(
            tooltip: 'Refrescar catálogos',
            onPressed: () {
              ref.invalidate(almacenCatalogProvider);
              ref.invalidate(cmovCatalogProvider);
              ref.read(mb51SelectedSucsProvider.notifier).state = const [];
              ref.invalidate(mb51SucursalesProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth > 900 ? 2 : 1;
          const spacing = 12.0;
          final fieldWidth = columns == 1
              ? constraints.maxWidth
              : (constraints.maxWidth - spacing) / columns;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        SizedBox(
                          width: fieldWidth,
                          child: DropdownButtonFormField<String?>(
                            key: ValueKey(sucValue),
                            initialValue: sucValue,
                            decoration: InputDecoration(
                              labelText: 'Sucursal (SUC)',
                              border: const OutlineInputBorder(),
                              isDense: true,
                              helperText: sucHelper,
                              suffixIcon: IconButton(
                                tooltip: 'Selección múltiple',
                                onPressed: sucursales.isEmpty
                                    ? null
                                    : () async {
                                        final options = sucursales
                                            .where((s) => s.suc.trim().isNotEmpty)
                                            .map((s) => _MultiOption<String>(s.suc, _sucLabel(s)))
                                            .toList();
                                        await _openMultiSelectDialog<String>(
                                          title: 'Seleccionar sucursales',
                                          options: options,
                                          selected: selectedSucs,
                                          onApply: (values) {
                                            ref.read(mb51SelectedSucsProvider.notifier).state = values;
                                          },
                                        );
                                      },
                                icon: Icon(
                                  Icons.playlist_add,
                                  color: _multiIconColor(
                                    context,
                                    selectedSucs.length,
                                    enabled: sucursales.isNotEmpty,
                                  ),
                                ),
                              ),
                            ),
                            items: [
                              DropdownMenuItem<String?>(
                                value: '',
                                child: Text(
                                  selectedAuthorizedSucs.length > 1 && !allSucsSelected
                                      ? '${selectedAuthorizedSucs.length} sucursales seleccionadas'
                                      : 'Selecciona sucursal',
                                ),
                              ),
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Todas autorizadas'),
                              ),
                              for (final s in sucursales)
                                if (s.suc.trim().isNotEmpty)
                                  DropdownMenuItem<String?>(
                                    value: s.suc,
                                    child: Text(_sucLabel(s), overflow: TextOverflow.ellipsis),
                                  ),
                            ],
                            onChanged: sucursalesAsync.isLoading || sucursales.isEmpty
                                ? null
                                : (value) {
                                    ref.read(mb51SelectedSucsProvider.notifier).state =
                                        value == null
                                        ? sucCodes
                                        : value.isEmpty
                                            ? const []
                                            : [value];
                                  },
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: TextField(
                            controller: _artCtrl,
                            onChanged: (value) {
                              if (_syncingArt) return;
                              final trimmed = value.trim();
                              ref.read(mb51SelectedArtsProvider.notifier).state =
                                  trimmed.isEmpty ? const [] : [trimmed];
                            },
                            decoration: InputDecoration(
                              labelText: 'Artículo (ART)',
                              border: OutlineInputBorder(),
                              isDense: true,
                              suffixIcon: IconButton(
                                tooltip: 'Selección múltiple',
                                onPressed: () async {
                                  await _openArtSearchDialog(
                                    selected: selectedArts,
                                    onApply: (values) {
                                      ref.read(mb51SelectedArtsProvider.notifier).state = values;
                                    },
                                  );
                                },
                                icon: Icon(
                                  Icons.playlist_add,
                                  color: _multiIconColor(context, selectedArts.length),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: DropdownButtonFormField<String?>(
                            key: ValueKey(almacenValue),
                            initialValue: almacenValue,
                            decoration: InputDecoration(
                              labelText: 'Almacén',
                              border: const OutlineInputBorder(),
                              isDense: true,
                              helperText: almacenHelper,
                              suffixIcon: IconButton(
                                tooltip: 'Selección múltiple',
                                onPressed: almacenes.isEmpty
                                    ? null
                                    : () async {
                                        final options = almacenes
                                            .where((a) => a.almacen.trim().isNotEmpty)
                                            .map((a) => _MultiOption<String>(a.almacen, a.label))
                                            .toList();
                                        await _openMultiSelectDialog<String>(
                                          title: 'Seleccionar almacenes',
                                          options: options,
                                          selected: selectedAlmacenes,
                                          onApply: (values) {
                                            ref.read(mb51SelectedAlmacenesProvider.notifier).state = values;
                                          },
                                        );
                                      },
                                icon: Icon(
                                  Icons.playlist_add,
                                  color: _multiIconColor(
                                    context,
                                    selectedAlmacenes.length,
                                    enabled: almacenes.isNotEmpty,
                                  ),
                                ),
                              ),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text('Todos')),
                              for (final a in almacenes)
                                if (a.almacen.trim().isNotEmpty)
                                  DropdownMenuItem<String?>(
                                    value: a.almacen,
                                    child: Text(a.label, overflow: TextOverflow.ellipsis),
                                  ),
                            ],
                            onChanged: almacenesAsync.isLoading
                                ? null
                                : (value) {
                                    ref.read(mb51SelectedAlmacenesProvider.notifier).state =
                                        value == null ? const [] : [value];
                                  },
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: DropdownButtonFormField<double?>(
                            key: ValueKey(clsmValue),
                            initialValue: clsmValue,
                            decoration: InputDecoration(
                              labelText: 'Clase de movimiento (CLSM)',
                              border: const OutlineInputBorder(),
                              isDense: true,
                              helperText: cmovHelper,
                              suffixIcon: IconButton(
                                tooltip: 'Selección múltiple',
                                onPressed: cmov.isEmpty
                                    ? null
                                    : () async {
                                        final options = cmov
                                            .where((c) => c.clsm != null)
                                            .map((c) => _MultiOption<double>(c.clsm!, c.label))
                                            .toList();
                                        await _openMultiSelectDialog<double>(
                                          title: 'Seleccionar clases de movimiento',
                                          options: options,
                                          selected: selectedClsms,
                                          onApply: (values) {
                                            ref.read(mb51SelectedClsmsProvider.notifier).state = values;
                                          },
                                        );
                                      },
                                icon: Icon(
                                  Icons.playlist_add,
                                  color: _multiIconColor(
                                    context,
                                    selectedClsms.length,
                                    enabled: cmov.isNotEmpty,
                                  ),
                                ),
                              ),
                            ),
                            items: [
                              const DropdownMenuItem<double?>(value: null, child: Text('Todas')),
                              for (final c in cmov)
                                if (c.clsm != null)
                                  DropdownMenuItem<double?>(
                                    value: c.clsm,
                                    child: Text(c.label, overflow: TextOverflow.ellipsis),
                                  ),
                            ],
                            onChanged: cmovAsync.isLoading
                                ? null
                                : (value) {
                                    ref.read(mb51SelectedClsmsProvider.notifier).state =
                                        value == null ? const [] : [value];
                                  },
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: TextField(
                            controller: _userCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Usuario (USER)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: TextField(
                            controller: _docCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Documento (DOCP)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: _RangeField(
                            label: 'Fecha documento (FCND)',
                            value: _fmtRange(_docRange),
                            onPick: _pickDocRange,
                            onClear: _docRange == null ? null : () => setState(() => _docRange = null),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: _RangeField(
                            label: 'Fecha contabilización (FCNC)',
                            value: _fmtRange(_contRange),
                            onPick: _pickContRange,
                            onClear: _contRange == null ? null : () => setState(() => _contRange = null),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: TextField(
                            controller: _txtCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Texto (TXT)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _clearFilters,
                          icon: const Icon(Icons.clear),
                          label: const Text('Limpiar'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _buscar,
                          icon: const Icon(Icons.search),
                          label: const Text('Buscar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RangeField extends StatelessWidget {
  const _RangeField({
    required this.label,
    required this.value,
    required this.onPick,
    this.onClear,
  });

  final String label;
  final String value;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPick,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: onClear == null
              ? const Icon(Icons.date_range)
              : IconButton(
                  onPressed: onClear,
                  icon: const Icon(Icons.clear),
                  tooltip: 'Limpiar',
                ),
        ),
        child: Text(value),
      ),
    );
  }
}

class _MultiOption<T> {
  final T value;
  final String label;

  const _MultiOption(this.value, this.label);
}
