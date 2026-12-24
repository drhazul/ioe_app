import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/jrq_models.dart';

class TraspasoArticuloFiltros {
  const TraspasoArticuloFiltros({
    this.buscarPor = 'DES',
    this.buscar = '',
    this.depa,
    this.subd,
    this.clas,
    this.scla,
    this.scla2,
    this.sph,
    this.cyl,
    this.adic,
  });

  final String buscarPor;
  final String buscar;
  final double? depa;
  final double? subd;
  final double? clas;
  final double? scla;
  final double? scla2;
  final double? sph;
  final double? cyl;
  final double? adic;

  Map<String, dynamic> toQuery() => {
    'buscarPor': buscarPor,
    if (buscar.trim().isNotEmpty) 'buscar': buscar.trim(),
    if (depa != null) 'depa': depa,
    if (subd != null) 'subd': subd,
    if (clas != null) 'clas': clas,
    if (scla != null) 'scla': scla,
    if (scla2 != null) 'scla2': scla2,
    if (sph != null) 'sph': sph,
    if (cyl != null) 'cyl': cyl,
    if (adic != null) 'adic': adic,
  };
}

class TraspasoArticuloFiltrosBar extends ConsumerStatefulWidget {
  const TraspasoArticuloFiltrosBar({
    super.key,
    required this.sucursal,
    this.front = 'DAT_JAA_TRAS',
    required this.onApply,
    required this.onClear,
    this.busy = false,
    this.sucursalOptions = const [],
    this.onSucursalChanged,
    this.initialDepa,
    this.initialSubd,
    this.autoApply = false,
  });

  final String sucursal;
  final String front;
  final Future<void> Function(TraspasoArticuloFiltros filtros) onApply;
  final Future<void> Function() onClear;
  final bool busy;
  final List<(String, String)> sucursalOptions;
  final ValueChanged<String>? onSucursalChanged;
  final double? initialDepa;
  final double? initialSubd;
  final bool autoApply;

  @override
  ConsumerState<TraspasoArticuloFiltrosBar> createState() =>
      _TraspasoArticuloFiltrosBarState();
}

class _TraspasoArticuloFiltrosBarState
    extends ConsumerState<TraspasoArticuloFiltrosBar> {
  final _buscarCtrl = TextEditingController();
  final _sphCtrl = TextEditingController();
  final _cylCtrl = TextEditingController();
  final _adicCtrl = TextEditingController();
  List<JrqDepaModel> _depas = const [];
  List<JrqSubdModel> _subds = const [];
  List<JrqClasModel> _clases = const [];
  List<JrqSclaModel> _sclas = const [];
  List<JrqScla2Model> _scla2s = const [];
  String _buscarPor = 'DES';
  double? _depa;
  double? _subd;
  double? _clas;
  double? _scla;
  double? _scla2;
  bool _loadingCatalogs = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDepas());
  }

  @override
  void dispose() {
    _buscarCtrl.dispose();
    _sphCtrl.dispose();
    _cylCtrl.dispose();
    _adicCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _sucursalFilter(),
          _dropdown<String>(
            width: 125,
            label: 'Buscar por',
            value: _buscarPor,
            options: const [
              ('ART', 'ART'),
              ('UPC', 'UPC'),
              ('DES', 'DES'),
              ('MODELO', 'MODELO'),
            ],
            onChanged: (value) => setState(() => _buscarPor = value ?? 'DES'),
          ),
          SizedBox(
            width: 215,
            child: TextField(
              controller: _buscarCtrl,
              decoration: const InputDecoration(
                labelText: 'Buscar',
                border: OutlineInputBorder(),
                isDense: true,
                constraints: BoxConstraints.tightFor(height: 40),
                contentPadding: EdgeInsets.symmetric(horizontal: 10),
              ),
              onSubmitted: (_) => _apply(),
            ),
          ),
          _hierarchyDropdown<JrqDepaModel>(
            label: 'DEPA',
            items: _depas,
            value: _depa,
            enabled: !_loadingCatalogs,
            itemValue: (item) => item.depa,
            itemLabel: (item) => _label(item.depa, item.ddepa),
            onChanged: (value) {
              setState(() => _depa = value);
              _loadSubds(value);
            },
          ),
          _hierarchyDropdown<JrqSubdModel>(
            label: 'SUBD',
            items: _subds,
            value: _subd,
            enabled: !_loadingCatalogs && _depa != null,
            itemValue: (item) => item.subd,
            itemLabel: (item) => _label(item.subd, item.dsubd),
            onChanged: (value) {
              setState(() => _subd = value);
              _loadClasses(value);
            },
          ),
          _hierarchyDropdown<JrqClasModel>(
            label: 'CLAS',
            items: _clases,
            value: _clas,
            enabled: !_loadingCatalogs && _subd != null,
            itemValue: (item) => item.clas,
            itemLabel: (item) => _label(item.clas, item.dclas),
            onChanged: (value) {
              setState(() => _clas = value);
              _loadSclas(value);
            },
          ),
          _hierarchyDropdown<JrqSclaModel>(
            label: 'SCLA',
            items: _sclas,
            value: _scla,
            enabled: !_loadingCatalogs && _clas != null,
            itemValue: (item) => item.scla,
            itemLabel: (item) => _label(item.scla, item.dscla),
            onChanged: (value) {
              setState(() => _scla = value);
              _loadScla2(value);
            },
          ),
          _hierarchyDropdown<JrqScla2Model>(
            label: 'SCLA2',
            items: _scla2s,
            value: _scla2,
            enabled: !_loadingCatalogs && _scla != null,
            itemValue: (item) => item.scla2,
            itemLabel: (item) => _label(item.scla2, item.dscla2),
            onChanged: (value) => setState(() => _scla2 = value),
          ),
          _numericFilter('SPH', _sphCtrl),
          _numericFilter('CYL', _cylCtrl),
          _numericFilter('ADIC', _adicCtrl),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.icon(
            onPressed: widget.busy || _loadingCatalogs ? null : _apply,
            icon: const Icon(Icons.search),
            label: const Text('Buscar'),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: widget.busy ? null : _clear,
            icon: const Icon(Icons.refresh),
            label: const Text('Limpiar'),
          ),
        ],
      ),
      if (_loadingCatalogs) const LinearProgressIndicator(minHeight: 2),
      if ((_error ?? '').isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_error!, style: const TextStyle(color: Colors.red)),
        ),
    ],
  );

  Widget _sucursalFilter() {
    if (widget.sucursalOptions.isEmpty) {
      return SizedBox(
        width: 125,
        child: TextFormField(
          initialValue: widget.sucursal,
          readOnly: true,
          decoration: const InputDecoration(
            labelText: 'SUC',
            border: OutlineInputBorder(),
            isDense: true,
            constraints: BoxConstraints.tightFor(height: 40),
            contentPadding: EdgeInsets.symmetric(horizontal: 10),
          ),
        ),
      );
    }
    final options = [...widget.sucursalOptions];
    if (widget.sucursal.isNotEmpty &&
        !options.any((option) => option.$1 == widget.sucursal)) {
      options.insert(0, (widget.sucursal, widget.sucursal));
    }
    final value = options.any((option) => option.$1 == widget.sucursal)
        ? widget.sucursal
        : '';
    return SizedBox(
      width: 150,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'SUC',
          border: OutlineInputBorder(),
          isDense: true,
          constraints: BoxConstraints.tightFor(height: 40),
          contentPadding: EdgeInsets.symmetric(horizontal: 10),
        ),
        items: [
          const DropdownMenuItem(value: '', child: Text('Todas')),
          ...options.map(
            (option) => DropdownMenuItem(
              value: option.$1,
              child: Text(option.$2, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
        onChanged: widget.busy
            ? null
            : (value) => widget.onSucursalChanged?.call(value ?? ''),
      ),
    );
  }

  Widget _numericFilter(String label, TextEditingController controller) =>
      SizedBox(
        width: 100,
        child: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
            constraints: const BoxConstraints.tightFor(height: 40),
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          onSubmitted: (_) => _apply(),
        ),
      );

  Widget _dropdown<T>({
    required double width,
    required String label,
    required T? value,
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      items: options
          .map(
            (item) => DropdownMenuItem<T>(
              value: item.$1,
              child: Text(item.$2, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: widget.busy ? null : onChanged,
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
      width: 112,
      child: DropdownButtonFormField<double?>(
        key: ValueKey('$label-$value-${items.length}'),
        initialValue: options.any((item) => item.value == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          constraints: const BoxConstraints.tightFor(height: 40),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        items: options,
        onChanged: enabled && !widget.busy ? onChanged : null,
      ),
    );
  }

  String _label(double value, String? description) {
    final code = value == value.toInt() ? value.toInt().toString() : '$value';
    final text = (description ?? '').trim();
    return text.isEmpty ? code : '$code - $text';
  }

  double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _loadDepas() async {
    if (!mounted) return;
    setState(() {
      _loadingCatalogs = true;
      _error = null;
    });
    try {
      final items = await JrqApi(
        ref.read(dioProvider),
        front: widget.front,
      ).fetchDepa();
      if (!mounted) return;
      setState(() => _depas = items);
      if (widget.initialDepa != null &&
          items.any((item) => item.depa == widget.initialDepa)) {
        final selectedDepa = widget.initialDepa!;
        if (!mounted) return;
        setState(() => _depa = selectedDepa);
        final subds = await JrqApi(
          ref.read(dioProvider),
          front: widget.front,
        ).fetchSubd(depa: selectedDepa);
        if (!mounted) return;
        setState(() => _subds = subds);
        if (widget.initialSubd != null &&
            subds.any((item) => item.subd == widget.initialSubd)) {
          final selectedSubd = widget.initialSubd!;
          if (!mounted) return;
          setState(() => _subd = selectedSubd);
          final classes = await JrqApi(
            ref.read(dioProvider),
            front: widget.front,
          ).fetchClas(subd: selectedSubd);
          if (!mounted) return;
          setState(() => _clases = classes);
        }
      }
      if (widget.autoApply) await _apply();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = apiErrorMessage(
            error,
            fallback: 'No se pudieron cargar los filtros de artículos.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingCatalogs = false);
    }
  }

  Future<void> _loadSubds(double? value) async {
    if (!mounted) return;
    setState(() {
      _subd = _clas = _scla = _scla2 = null;
      _subds = const [];
      _clases = const [];
      _sclas = const [];
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(
        ref.read(dioProvider),
        front: widget.front,
      ).fetchSubd(depa: value),
      (items) => _subds = items,
    );
  }

  Future<void> _loadClasses(double? value) async {
    if (!mounted) return;
    setState(() {
      _clas = _scla = _scla2 = null;
      _clases = const [];
      _sclas = const [];
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(
        ref.read(dioProvider),
        front: widget.front,
      ).fetchClas(subd: value),
      (items) => _clases = items,
    );
  }

  Future<void> _loadSclas(double? value) async {
    if (!mounted) return;
    setState(() {
      _scla = _scla2 = null;
      _sclas = const [];
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(
        ref.read(dioProvider),
        front: widget.front,
      ).fetchScla(clas: value),
      (items) => _sclas = items,
    );
  }

  Future<void> _loadScla2(double? value) async {
    if (!mounted) return;
    setState(() {
      _scla2 = null;
      _scla2s = const [];
    });
    if (value == null) return;
    await _loadFilter(
      () => JrqApi(
        ref.read(dioProvider),
        front: widget.front,
      ).fetchScla2(scla: value),
      (items) => _scla2s = items,
    );
  }

  Future<void> _loadFilter<T>(
    Future<List<T>> Function() request,
    void Function(List<T>) assign,
  ) async {
    if (!mounted) return;
    setState(() {
      _loadingCatalogs = true;
      _error = null;
    });
    try {
      final items = await request();
      if (mounted) setState(() => assign(items));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = apiErrorMessage(
            error,
            fallback: 'No se pudo cargar una jerarquía de artículos.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingCatalogs = false);
    }
  }

  Future<void> _apply() => widget.onApply(
    TraspasoArticuloFiltros(
      buscarPor: _buscarPor,
      buscar: _buscarCtrl.text,
      depa: _depa,
      subd: _subd,
      clas: _clas,
      scla: _scla,
      scla2: _scla2,
      sph: _number(_sphCtrl.text),
      cyl: _number(_cylCtrl.text),
      adic: _number(_adicCtrl.text),
    ),
  );

  Future<void> _clear() async {
    if (!mounted) return;
    setState(() {
      _buscarPor = 'DES';
      _buscarCtrl.clear();
      _sphCtrl.clear();
      _cylCtrl.clear();
      _adicCtrl.clear();
      _depa = _subd = _clas = _scla = _scla2 = null;
      _subds = const [];
      _clases = const [];
      _sclas = const [];
      _scla2s = const [];
      _error = null;
    });
    await widget.onClear();
  }
}
