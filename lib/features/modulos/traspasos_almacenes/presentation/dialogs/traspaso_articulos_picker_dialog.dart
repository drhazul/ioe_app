import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_models.dart';
import 'package:ioe_app/features/modulos/catalogo/datart_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';

class TraspasoArticuloSeleccionado {
  const TraspasoArticuloSeleccionado({
    required this.articulo,
    required this.cantidad,
  });

  final DatArtModel articulo;
  final double cantidad;
}

class TraspasoArticulosPickerDialog extends ConsumerStatefulWidget {
  const TraspasoArticulosPickerDialog({
    super.key,
    required this.sucursal,
    required this.onAdd,
    required this.onCancel,
    this.soloInsumosTaller = false,
  });

  final String sucursal;
  final Future<void> Function(List<TraspasoArticuloSeleccionado>) onAdd;
  final VoidCallback onCancel;
  final bool soloInsumosTaller;

  @override
  ConsumerState<TraspasoArticulosPickerDialog> createState() =>
      _TraspasoArticulosPickerDialogState();
}

class _TraspasoArticulosPickerDialogState
    extends ConsumerState<TraspasoArticulosPickerDialog> {
  final _searchCtrl = TextEditingController();
  final _sphCtrl = TextEditingController();
  final _cylCtrl = TextEditingController();
  final _adicCtrl = TextEditingController();
  final Map<String, DatArtModel> _selected = {};
  final Map<String, String> _quantities = {};
  List<DatArtModel> _results = const [];
  List<JrqDepaModel> _depas = const [];
  List<JrqSubdModel> _subds = const [];
  List<JrqClasModel> _classes = const [];
  List<JrqSclaModel> _sclas = const [];
  List<JrqScla2Model> _scla2s = const [];
  String _searchBy = 'DES';
  late final String _sucursal = widget.sucursal;
  int _page = 1;
  int _total = 0;
  static const int _pageSize = 25;
  double? _depa;
  double? _subd;
  double? _clas;
  double? _scla;
  double? _scla2;
  bool _loadingFilters = false;
  bool _searching = false;
  bool _savingSelection = false;
  bool _hasSearched = false;
  bool _initialized = false;
  String? _filterError;
  String? _searchError;

  static const double _depaTaller = 3;
  static const double _subdInsumos = 302;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _sphCtrl.dispose();
    _cylCtrl.dispose();
    _adicCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadDepas());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Agregar artículos',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        _filters(),
        const SizedBox(height: 8),
        if ((_filterError ?? '').isNotEmpty) _inlineError(_filterError!),
        if (_searching) const LinearProgressIndicator(minHeight: 2),
        if ((_searchError ?? '').isNotEmpty) _inlineError(_searchError!),
        Expanded(child: _resultList()),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Text('Artículos seleccionados (${_selected.length})'),
              const Spacer(),
              TextButton(
                onPressed: _savingSelection ? null : widget.onCancel,
                child: const Text('Volver al documento'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _savingSelection || _selected.isEmpty
                    ? null
                    : _finishSelection,
                icon: _savingSelection
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: const Text('Agregar al traspaso'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filters() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Filtros de búsqueda'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 150,
            child: TextFormField(
              initialValue: _sucursal,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'SUC',
                border: OutlineInputBorder(),
                isDense: true,
                constraints: BoxConstraints.tightFor(height: 40),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                suffixIcon: Icon(Icons.arrow_drop_down, size: 20),
                suffixIconConstraints: BoxConstraints.tightFor(width: 32),
              ),
            ),
          ),
          _filterDropdown<String>(
            width: 150,
            label: 'Buscar por',
            value: _searchBy,
            enabled: !_searching,
            options: const [
              ('ART', 'ART'),
              ('UPC', 'UPC'),
              ('DES', 'DES'),
              ('MODELO', 'MODELO'),
            ],
            onChanged: (value) => setState(() => _searchBy = value ?? 'DES'),
          ),
          SizedBox(
            width: 270,
            child: TextField(
              controller: _searchCtrl,
              enabled: !_searching,
              onSubmitted: (_) => _runSearch(),
              decoration: const InputDecoration(
                labelText: 'Buscar',
                border: OutlineInputBorder(),
                isDense: true,
                constraints: BoxConstraints.tightFor(height: 40),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
            ),
          ),
          _hierarchyDropdown<JrqDepaModel>(
            label: 'DEPA',
            items: _depas,
            value: _depa,
            enabled: !_loadingFilters && !widget.soloInsumosTaller,
            itemValue: (item) => item.depa,
            itemLabel: (item) => _optionLabel(item.depa, item.ddepa),
            onChanged: (value) {
              setState(() => _depa = value);
              _loadSubds(value);
            },
          ),
          _hierarchyDropdown<JrqSubdModel>(
            label: 'SUBD',
            items: _subds,
            value: _subd,
            enabled:
                !_loadingFilters &&
                _depa != null &&
                !widget.soloInsumosTaller,
            itemValue: (item) => item.subd,
            itemLabel: (item) => _optionLabel(item.subd, item.dsubd),
            onChanged: (value) {
              setState(() => _subd = value);
              _loadClasses(value);
            },
          ),
          _hierarchyDropdown<JrqClasModel>(
            label: 'CLAS',
            items: _classes,
            value: _clas,
            enabled: !_loadingFilters && _subd != null,
            itemValue: (item) => item.clas,
            itemLabel: (item) => _optionLabel(item.clas, item.dclas),
            onChanged: (value) {
              setState(() => _clas = value);
              _loadSclas(value);
            },
          ),
          _hierarchyDropdown<JrqSclaModel>(
            label: 'SCLA',
            items: _sclas,
            value: _scla,
            enabled: !_loadingFilters && _clas != null,
            itemValue: (item) => item.scla,
            itemLabel: (item) => _optionLabel(item.scla, item.dscla),
            onChanged: (value) {
              setState(() => _scla = value);
              _loadScla2(value);
            },
          ),
          _hierarchyDropdown<JrqScla2Model>(
            label: 'SCLA2',
            items: _scla2s,
            value: _scla2,
            enabled: !_loadingFilters && _scla != null,
            itemValue: (item) => item.scla2,
            itemLabel: (item) => _optionLabel(item.scla2, item.dscla2),
            onChanged: (value) => setState(() => _scla2 = value),
          ),
          _numericFilter('SPH', _sphCtrl),
          _numericFilter('CYL', _cylCtrl),
          _numericFilter('ADIC', _adicCtrl),
          FilledButton.icon(
            onPressed: _searching ? null : _runSearch,
            icon: const Icon(Icons.search),
            label: const Text('Buscar'),
          ),
          OutlinedButton.icon(
            onPressed: _searching ? null : _clearFilters,
            icon: const Icon(Icons.refresh),
            label: const Text('Limpiar'),
          ),
        ],
      ),
    ],
  );

  Widget _numericFilter(String label, TextEditingController controller) =>
      SizedBox(
        width: 117,
        child: TextField(
          controller: controller,
          enabled: !_searching,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
            constraints: const BoxConstraints.tightFor(height: 40),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
          ),
        ),
      );

  Widget _filterDropdown<T>({
    required double width,
    required String label,
    required T? value,
    required bool enabled,
    required List<(T, String)> options,
    required ValueChanged<T?> onChanged,
  }) => SizedBox(
    width: width,
    child: DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        constraints: const BoxConstraints.tightFor(height: 40),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      items: options
          .map(
            (option) => DropdownMenuItem<T>(
              value: option.$1,
              child: Text(option.$2, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: enabled ? onChanged : null,
    ),
  );

  Widget _hierarchyDropdown<T>({
    required String label,
    required List<T> items,
    required double? value,
    required bool enabled,
    required double Function(T) itemValue,
    required String Function(T) itemLabel,
    required ValueChanged<double?> onChanged,
  }) {
    final options = <DropdownMenuItem<double?>>[
      const DropdownMenuItem(value: null, child: Text('')),
      ...items.map(
        (item) => DropdownMenuItem(
          value: itemValue(item),
          child: Text(itemLabel(item), overflow: TextOverflow.ellipsis),
        ),
      ),
    ];
    return SizedBox(
      width: 117,
      child: DropdownButtonFormField<double?>(
        key: ValueKey('$label-$value-${items.length}'),
        initialValue: options.any((option) => option.value == value)
            ? value
            : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          constraints: const BoxConstraints.tightFor(height: 40),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
        ),
        items: options,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }

  Widget _resultList() {
    return Column(
      children: [
        _resultsPager(),
        Expanded(
          child: _results.isEmpty
              ? Center(
                  child: Text(
                    _searching
                        ? 'Buscando artículos…'
                        : !_hasSearched
                        ? 'Captura filtros y presiona Buscar.'
                        : 'Sin artículos para estos filtros.',
                  ),
                )
              : ListView.separated(
                  itemCount: _results.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final article = _results[index];
                    final added = _selected.containsKey(article.art);
                    return SizedBox(
                      height: 63,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${article.art} | ${article.des ?? ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text('Costo ${_money(article.ctop ?? 0)}'),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 42,
                            height: 42,
                            child: IconButton.outlined(
                              tooltip: added
                                  ? 'Agregar otra unidad (${_quantities[article.art]})'
                                  : 'Agregar artículo',
                              onPressed: () => _askQuantity(article),
                              icon: const Icon(Icons.add),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _resultsPager() {
    final start = _total == 0 ? 0 : ((_page - 1) * _pageSize) + 1;
    final end = (_page * _pageSize).clamp(0, _total);
    final lastPage = _total == 0 ? 1 : ((_total - 1) ~/ _pageSize) + 1;
    return Row(
      children: [
        Text('Artículos $start–$end de $_total'),
        const Spacer(),
        IconButton(
          tooltip: 'Primera página',
          onPressed: _searching || _page <= 1 ? null : () => _goToPage(1),
          icon: const Icon(Icons.first_page),
        ),
        IconButton(
          tooltip: 'Página anterior',
          onPressed: _searching || _page <= 1
              ? null
              : () => _goToPage(_page - 1),
          icon: const Icon(Icons.chevron_left),
        ),
        Text('Página $_page de $lastPage'),
        IconButton(
          tooltip: 'Página siguiente',
          onPressed: _searching || _page >= lastPage
              ? null
              : () => _goToPage(_page + 1),
          icon: const Icon(Icons.chevron_right),
        ),
        IconButton(
          tooltip: 'Última página',
          onPressed: _searching || _page >= lastPage
              ? null
              : () => _goToPage(lastPage),
          icon: const Icon(Icons.last_page),
        ),
      ],
    );
  }

  Future<void> _goToPage(int page) async {
    setState(() => _page = page);
    await _runSearch(page: page);
  }

  Widget _inlineError(String message) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(message, style: const TextStyle(color: Colors.red)),
    ),
  );

  String _optionLabel(double value, String? description) {
    final label = value == value.toInt() ? value.toInt().toString() : '$value';
    final detail = (description ?? '').trim();
    return detail.isEmpty ? label : '$label - $detail';
  }

  double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _loadDepas() async {
    setState(() {
      _loadingFilters = true;
      _filterError = null;
    });
    try {
      final items = await JrqApi(ref.read(dioProvider)).fetchDepa();
      if (mounted) {
        setState(() {
          _depas = items;
          if (widget.soloInsumosTaller) _depa = _depaTaller;
        });
      }
      if (widget.soloInsumosTaller &&
          items.any((item) => item.depa == _depaTaller)) {
        await _loadSubds(_depaTaller);
        if (!mounted) return;
        final hasWorkshopInputs = _subds.any(
          (item) => item.subd == _subdInsumos,
        );
        setState(() => _subd = hasWorkshopInputs ? _subdInsumos : null);
        if (hasWorkshopInputs) {
          await _loadClasses(_subdInsumos);
          if (!mounted) return;
          await _runSearch();
        }
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _filterError = apiErrorMessage(
            error,
            fallback: 'No se pudieron cargar los filtros de artículos.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingFilters = false);
    }
  }

  Future<void> _loadSubds(double? value) async {
    setState(() {
      _subd = _clas = _scla = _scla2 = null;
      _subds = const [];
      _classes = const [];
      _sclas = const [];
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(ref.read(dioProvider)).fetchSubd(depa: value),
      (items) => _subds = items,
    );
  }

  Future<void> _loadClasses(double? value) async {
    setState(() {
      _clas = _scla = _scla2 = null;
      _classes = const [];
      _sclas = const [];
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(ref.read(dioProvider)).fetchClas(subd: value),
      (items) => _classes = items,
    );
  }

  Future<void> _loadSclas(double? value) async {
    setState(() {
      _scla = _scla2 = null;
      _sclas = const [];
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(ref.read(dioProvider)).fetchScla(clas: value),
      (items) => _sclas = items,
    );
  }

  Future<void> _loadScla2(double? value) async {
    setState(() {
      _scla2 = null;
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(ref.read(dioProvider)).fetchScla2(scla: value),
      (items) => _scla2s = items,
    );
  }

  Future<void> _loadFilter<T>(
    Future<List<T>> Function() request,
    void Function(List<T>) assign,
  ) async {
    setState(() {
      _loadingFilters = true;
      _filterError = null;
    });
    try {
      final items = await request();
      if (mounted) setState(() => assign(items));
    } catch (error) {
      if (mounted) {
        setState(
          () => _filterError = apiErrorMessage(
            error,
            fallback: 'No se pudo cargar una jerarquía de artículos.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingFilters = false);
    }
  }

  Future<void> _runSearch({int page = 1}) async {
    final depa = widget.soloInsumosTaller ? _depaTaller : _depa;
    final subd = widget.soloInsumosTaller ? _subdInsumos : _subd;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final term = _searchCtrl.text.trim();
      final result = await ref
          .read(datArtApiProvider)
          .fetchArticulosPaged(
            suc: _sucursal,
            sucExact: true,
            art: _searchBy == 'ART' && term.isNotEmpty ? term : null,
            upc: _searchBy == 'UPC' && term.isNotEmpty ? term : null,
            des: _searchBy == 'DES' && term.isNotEmpty ? term : null,
            modelo: _searchBy == 'MODELO' && term.isNotEmpty ? term : null,
            depa: depa,
            subd: subd,
            clas: _clas,
            scla: _scla,
            scla2: _scla2,
            sph: _number(_sphCtrl.text),
            cyl: _number(_cylCtrl.text),
            adic: _number(_adicCtrl.text),
            page: page,
            limit: _pageSize,
            view: 'lite',
          );
      if (mounted) {
        setState(() {
          _results = result.items;
          _total = result.total;
          _page = result.page;
          _hasSearched = true;
          if (result.items.isEmpty && result.total == 0) {
            _searchError = 'Sin artículos para estos filtros.';
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _searchError = apiErrorMessage(
            error,
            fallback: 'No se pudieron consultar los artículos.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _clearFilters() {
    setState(() {
      _searchBy = 'DES';
      _searchCtrl.clear();
      _sphCtrl.clear();
      _cylCtrl.clear();
      _adicCtrl.clear();
      _depa = widget.soloInsumosTaller ? _depaTaller : null;
      _subd = widget.soloInsumosTaller ? _subdInsumos : null;
      _clas = _scla = _scla2 = null;
      if (!widget.soloInsumosTaller) {
        _subds = const [];
        _classes = const [];
      }
      _sclas = const [];
      _scla2s = const [];
      _results = const [];
      _total = 0;
      _page = 1;
      _hasSearched = false;
      _searchError = null;
      _filterError = null;
    });
    if (widget.soloInsumosTaller) {
      _loadClasses(_subdInsumos);
      _runSearch();
    }
  }

  Future<void> _askQuantity(DatArtModel article) async {
    final controller = TextEditingController(text: '1');
    final quantity = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Cantidad ${article.art}'),
        content: SizedBox(
          width: 280,
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Cantidad',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) {
              final value = _number(controller.text);
              if (value != null && value > 0) {
                Navigator.of(dialogContext).pop(value);
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final value = _number(controller.text);
              if (value != null && value > 0) {
                Navigator.of(dialogContext).pop(value);
              }
            },
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || quantity == null || quantity <= 0) return;
    setState(() {
      _selected[article.art] = article;
      final current = _number(_quantities[article.art] ?? '') ?? 0;
      _quantities[article.art] = '${current + quantity}';
      _searchError = null;
    });
  }

  Future<void> _finishSelection() async {
    final selected = <TraspasoArticuloSeleccionado>[];
    for (final article in _selected.values) {
      final quantity = _number(_quantities[article.art] ?? '');
      if (quantity == null || quantity <= 0) {
        setState(
          () => _searchError =
              'Captura una cantidad mayor a cero para ${article.art}.',
        );
        return;
      }
      selected.add(
        TraspasoArticuloSeleccionado(articulo: article, cantidad: quantity),
      );
    }
    setState(() => _savingSelection = true);
    try {
      await widget.onAdd(selected);
    } finally {
      if (mounted) setState(() => _savingSelection = false);
    }
  }

  String _money(double value) => '\$${value.toStringAsFixed(2)}';
}
