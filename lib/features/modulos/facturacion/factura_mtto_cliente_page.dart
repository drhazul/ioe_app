import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/api_error.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_mtto_cliente_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/cliente_form_page.dart'
    show UpperCaseTextFormatter;
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_models.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/clientes_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/datcatreg_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/clientes/datcatuso_providers.dart';

const _facturaMttoCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'FACTURA_MTTOCLIENTE',
  backendCode: 'factclientshp',
);
const _creditoCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'GES_CRED',
  backendCode: 'factclientshp',
);

class FacturaMttoClientePage extends ConsumerStatefulWidget {
  const FacturaMttoClientePage({super.key, this.mostrarCredito = false});

  final bool mostrarCredito;

  @override
  ConsumerState<FacturaMttoClientePage> createState() =>
      _FacturaMttoClientePageState();
}

class _FacturaMttoClientePageState
    extends ConsumerState<FacturaMttoClientePage> {
  static const String _selectDefault = 'SELECCIONAR';
  static const int _regimenDefault = 0;

  final _searchCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _razonCtrl = TextEditingController();
  final _rfcCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _codigoPostalCtrl = TextEditingController();
  final _domiCtrl = TextEditingController();
  final _ncelCtrl = TextEditingController();
  final _aliasCtrl = TextEditingController();
  final _creditoCtrl = TextEditingController();
  final _upperFormatter = UpperCaseTextFormatter();

  String _searchBy = 'NOMBRE';
  String? _sucFilter;
  Set<String>? _lastAllowed;
  FactClientShpModel? _selectedClient;
  bool _saving = false;
  String? _rfcEmisor;
  String? _usoCfdi;
  int? _regimenFiscal;

  @override
  void initState() {
    super.initState();
    _rfcEmisor = _selectDefault;
    _usoCfdi = _selectDefault;
    _regimenFiscal = _regimenDefault;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _razonCtrl.dispose();
    _rfcCtrl.dispose();
    _emailCtrl.dispose();
    _codigoPostalCtrl.dispose();
    _domiCtrl.dispose();
    _ncelCtrl.dispose();
    _aliasCtrl.dispose();
    _creditoCtrl.dispose();
    super.dispose();
  }

  String get _vista => widget.mostrarCredito ? 'credito' : 'mtto';

  FacturaClientesFilter _filterFor(List<String> allowedSucs) {
    final selectedSuc = _sucFilter != null && allowedSucs.contains(_sucFilter)
        ? _sucFilter
        : null;
    return FacturaClientesFilter(suc: selectedSuc, vista: _vista);
  }

  @override
  Widget build(BuildContext context) {
    final permissionQuery = widget.mostrarCredito
        ? _creditoCrudQuery
        : _facturaMttoCrudQuery;
    final permissionAsync = ref.watch(
      effectiveFrontCrudPermissionProvider(permissionQuery),
    );

    if (permissionAsync.isLoading || permissionAsync.hasError) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Facturación · Mantenimiento de clientes'),
        ),
        body: permissionAsync.isLoading
            ? const Center(child: CircularProgressIndicator())
            : _accessMessage('No se pudieron validar permisos.'),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Facturación · Mantenimiento de clientes'),
      ),
      body: permissionAsync.when(
        data: (permission) => permission.canRead
            ? _buildAuthorizedContent(permission.canUpdate)
            : _accessMessage('No tienes permiso de lectura para clientes.'),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _accessMessage(
          apiErrorMessage(error, fallback: 'No se pudieron validar permisos.'),
        ),
      ),
    );
  }

  Widget _buildAuthorizedContent(bool canUpdate) {
    final allowedSucsAsync = ref.watch(
      facturaMttoAllowedSucursalesProvider(_vista),
    );
    if (allowedSucsAsync.isLoading || allowedSucsAsync.hasError) {
      return allowedSucsAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _accessMessage('Error al cargar sucursales autorizadas.');
    }
    return allowedSucsAsync.when(
      data: (allowedSucs) {
        final normalizedAllowed = allowedSucs
            .map((code) => code.trim().toUpperCase())
            .where((code) => code.isNotEmpty)
            .toSet()
            .toList();
        final currentAllowed = normalizedAllowed.toSet();
        if (_lastAllowed != null &&
            (_lastAllowed!.length != currentAllowed.length ||
                !_lastAllowed!.containsAll(currentAllowed))) {
          _selectedClient = null;
          if (_sucFilter != null && !currentAllowed.contains(_sucFilter)) {
            _sucFilter = null;
          }
        }
        _lastAllowed = currentAllowed;
        if (normalizedAllowed.isEmpty) {
          return _accessMessage(
            'No tienes sucursales autorizadas para consultar clientes.',
          );
        }

        final sucursalesAsync = ref.watch(
          sucursalesForFrontProvider(
            widget.mostrarCredito ? 'GES_CRED' : 'FACTURA_MTTOCLIENTE',
          ),
        );
        final filter = _filterFor(normalizedAllowed);
        final clientsAsync = ref.watch(facturaClientesProvider(filter));
        if (clientsAsync.isLoading || clientsAsync.hasError) {
          return clientsAsync.isLoading
              ? const Center(child: CircularProgressIndicator())
              : _accessMessage('Error al cargar clientes.');
        }
        return sucursalesAsync.when(
          data: (sucursales) => clientsAsync.when(
            data: (clientes) => _buildContent(
              clientes,
              normalizedAllowed,
              sucursales,
              context,
              canUpdate,
              filter,
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                Center(child: Text('Error al cargar clientes: $error')),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              Center(child: Text('Error al cargar sucursales: $error')),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          Center(child: Text('Error al cargar sucursales autorizadas: $error')),
    );
  }

  Widget _accessMessage(String message) => Center(
    child: Padding(padding: const EdgeInsets.all(20), child: Text(message)),
  );

  Widget _buildContent(
    List<FactClientShpModel> clientes,
    List<String> allowedSucs,
    List<SucursalModel> sucursales,
    BuildContext context,
    bool canUpdate,
    FacturaClientesFilter filter,
  ) {
    final allowedCodes = allowedSucs.toSet();
    final selectedSuc = filter.suc?.trim().toUpperCase();
    final scopedClients = clientes.where((client) {
      final suc = (client.suc ?? '').trim().toUpperCase();
      return allowedCodes.contains(suc) &&
          (selectedSuc == null || suc == selectedSuc);
    }).toList();
    final filtered = _filter(scopedClients);

    if (_sucFilter == null && allowedSucs.length == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final normalized = allowedSucs.first.trim().toUpperCase();
        if (normalized.isEmpty) return;
        setState(() => _sucFilter = normalized);
      });
    }

    if (_selectedClient != null &&
        !filtered.any((c) => c.idc == _selectedClient!.idc)) {
      _selectedClient = null;
    }

    final listPanel = _FacturaClientesList(
      clientes: filtered,
      selected: _selectedClient,
      onSelect: (cliente) {
        setState(() {
          _selectedClient = cliente;
          _applyCliente(cliente);
        });
      },
    );

    final detailPanel = _buildEditor(
      filtered,
      allowedSucs,
      sucursales,
      context,
      canUpdate,
      filter,
    );

    final isNarrow = MediaQuery.of(context).size.width < 900;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _SearchBar(
            controller: _searchCtrl,
            searchBy: _searchBy,
            onSearchByChanged: (value) => setState(() => _searchBy = value),
            onSearch: () => setState(() {}),
            onClear: () => setState(() {
              _searchCtrl.clear();
              _selectedClient = null;
            }),
            onRefresh: () => _refreshClients(filter),
            branchDropdown: _buildBranchDropdown(allowedSucs, sucursales),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: isNarrow
                ? Column(
                    children: [
                      Expanded(child: listPanel),
                      const SizedBox(height: 10),
                      Expanded(child: detailPanel),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: listPanel),
                      const SizedBox(width: 12),
                      Expanded(child: detailPanel),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBranchDropdown(
    List<String> allowedSucs,
    List<SucursalModel> sucursales,
  ) {
    final normalizedAllowed = allowedSucs
        .map((code) => code.trim().toUpperCase())
        .where((code) => code.isNotEmpty)
        .toList();
    final options = normalizedAllowed.toSet().toList();
    final selectedValue = options.contains(_sucFilter) ? _sucFilter : null;

    final labels = <String, String>{
      for (final suc in sucursales)
        suc.suc.trim().toUpperCase(): suc.desc?.trim() ?? '',
    };

    final items = <DropdownMenuItem<String?>>[
      const DropdownMenuItem(value: null, child: Text('Todas las sucursales')),
      for (final code in options)
        DropdownMenuItem(
          value: code,
          child: Text(
            labels[code]?.isNotEmpty == true ? '$code - ${labels[code]}' : code,
          ),
        ),
    ];

    return DropdownButton<String?>(
      value: selectedValue,
      items: items,
      onChanged: (value) {
        setState(() {
          _sucFilter = value;
          _selectedClient = null;
        });
      },
    );
  }

  Widget _buildEditor(
    List<FactClientShpModel> clients,
    List<String> allowedSucs,
    List<SucursalModel> sucursales,
    BuildContext context,
    bool canUpdate,
    FacturaClientesFilter filter,
  ) {
    if (_selectedClient == null) {
      return const Card(
        elevation: 0,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Center(
            child: Text('Selecciona un cliente para editar sus datos'),
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!canUpdate)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Solo lectura: no tienes permiso de actualización.',
                  ),
                ),
              _DetailRow(label: 'IDC', value: _selectedClient!.idc.toString()),
              _DetailRow(label: 'Sucursal', value: _selectedClient!.suc ?? '-'),
              if (widget.mostrarCredito)
                _LabeledField(
                  label: 'Límite de crédito',
                  child: TextFormField(
                    controller: _creditoCtrl,
                    enabled: !_saving && canUpdate,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (text.isEmpty) return null;
                      if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text) ||
                          double.tryParse(text)?.isFinite != true) {
                        return 'Ingresa importe válido con hasta 2 decimales';
                      }
                      return null;
                    },
                  ),
                ),
              const SizedBox(height: 12),
              _LabeledField(
                label: 'Alias/Óptica',
                child: TextFormField(
                  controller: _aliasCtrl,
                  enabled: !_saving && canUpdate,
                  inputFormatters: [_upperFormatter],
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              _LabeledField(
                label: 'Razón social *',
                child: TextFormField(
                  controller: _razonCtrl,
                  enabled: !_saving && canUpdate,
                  inputFormatters: [_upperFormatter],
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Requerido'
                      : null,
                ),
              ),
              _LabeledField(
                label: 'RFC receptor *',
                child: TextFormField(
                  controller: _rfcCtrl,
                  enabled: !_saving && canUpdate,
                  inputFormatters: [_upperFormatter],
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: _validateRfc,
                ),
              ),
              _LabeledField(
                label: 'RFC emisor *',
                child: _buildRfcEmisorDropdown(
                  sucursales,
                  allowedSucs,
                  canUpdate,
                ),
              ),
              _LabeledField(
                label: 'Domicilio',
                child: TextFormField(
                  controller: _domiCtrl,
                  enabled: !_saving && canUpdate,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              _LabeledField(
                label: 'Email receptor *',
                child: TextFormField(
                  controller: _emailCtrl,
                  enabled: !_saving && canUpdate,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Requerido'
                      : null,
                ),
              ),
              _LabeledField(
                label: 'Tel o Cel',
                child: TextFormField(
                  controller: _ncelCtrl,
                  enabled: !_saving && canUpdate,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: _validateTelefono,
                ),
              ),
              _LabeledField(
                label: 'Código postal *',
                child: TextFormField(
                  controller: _codigoPostalCtrl,
                  enabled: !_saving && canUpdate,
                  inputFormatters: [_upperFormatter],
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Requerido'
                      : null,
                ),
              ),
              _LabeledField(
                label: 'Regimen fiscal receptor *',
                child: _buildRegimenDropdown(canUpdate),
              ),
              _LabeledField(
                label: 'Uso CFDI *',
                child: _buildUsoCfdiDropdown(canUpdate),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _saving || !canUpdate ? null : _clearSelection,
                    child: const Text('CANCELAR'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving || !canUpdate
                        ? null
                        : () => _submit(canUpdate: canUpdate, filter: filter),
                    child: Text(_saving ? 'Guardando...' : 'Guardar cambios'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRfcEmisorDropdown(
    List<SucursalModel> sucursales,
    List<String> allowedSucs,
    bool canUpdate,
  ) {
    final normalizedAllowed = allowedSucs
        .map((code) => code.trim().toUpperCase())
        .where((code) => code.isNotEmpty)
        .toList();
    final filtered = sucursales
        .where((s) => normalizedAllowed.contains(s.suc.trim().toUpperCase()))
        .toList();

    if (filtered.isEmpty) {
      return const InputDecorator(
        decoration: InputDecoration(
          border: OutlineInputBorder(),
          isDense: true,
        ),
        child: Text('No hay sucursales disponibles'),
      );
    }

    final byRfc = <String, String>{};
    for (var i = 0; i < filtered.length; i++) {
      final suc = filtered[i];
      final rfc = (suc.rfc ?? '').trim();
      if (rfc.isEmpty) continue;
      if (byRfc.containsKey(rfc)) continue;
      final label = suc.desc?.trim().isNotEmpty == true
          ? '${suc.desc} - $rfc'
          : '$rfc (${suc.suc})';
      byRfc[rfc] = label;
    }

    final items = <DropdownMenuItem<String>>[
      _menuItem<String>(_selectDefault, _selectDefault, 0),
      for (var i = 0; i < byRfc.length; i++)
        _menuItem<String>(
          byRfc.keys.elementAt(i),
          byRfc.values.elementAt(i),
          i + 1,
        ),
    ];

    final currentSelection = items.any((e) => e.value == _rfcEmisor)
        ? _rfcEmisor
        : _selectDefault;

    return DropdownButtonFormField<String>(
      key: ValueKey(currentSelection),
      initialValue: currentSelection,
      items: items,
      isExpanded: true,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: _saving || !canUpdate
          ? null
          : (value) => setState(() => _rfcEmisor = value ?? _selectDefault),
      validator: (value) => _isSelectPlaceholder(value) ? 'Requerido' : null,
    );
  }

  Widget _buildRegimenDropdown(bool canUpdate) {
    final regAsync = ref.watch(
      datCatRegListProvider(
        (widget.mostrarCredito ? 'GES_CRED' : 'FACTURA_MTTOCLIENTE'),
      ),
    );
    return regAsync.when(
      data: (regs) {
        final items = <DropdownMenuItem<int>>[
          _menuItem<int>(_regimenDefault, _selectDefault, 0),
        ];
        for (var i = 0; i < regs.length; i++) {
          final r = regs[i];
          items.add(
            _menuItem<int>(
              r.codigo,
              '${r.codigo} - ${r.descripcion ?? ''}',
              i + 1,
            ),
          );
        }
        final currentSelection =
            items.any((item) => item.value == _regimenFiscal)
            ? _regimenFiscal
            : _regimenDefault;
        return DropdownButtonFormField<int>(
          key: ValueKey(currentSelection),
          isExpanded: true,
          initialValue: currentSelection,
          items: items,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: _saving || !canUpdate
              ? null
              : (value) => setState(() => _regimenFiscal = value),
          validator: (value) =>
              value == null || value <= 0 ? 'Requerido' : null,
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _buildUsoCfdiDropdown(bool canUpdate) {
    final usoAsync = ref.watch(
      datCatUsoListProvider(
        (widget.mostrarCredito ? 'GES_CRED' : 'FACTURA_MTTOCLIENTE'),
      ),
    );
    return usoAsync.when(
      data: (usos) {
        final items = <DropdownMenuItem<String>>[
          _menuItem<String>(_selectDefault, _selectDefault, 0),
        ];
        for (var i = 0; i < usos.length; i++) {
          final uso = usos[i];
          items.add(
            _menuItem<String>(
              uso.usoCfdi,
              '${uso.usoCfdi} - ${uso.descripcion ?? ''}',
              i + 1,
            ),
          );
        }
        final currentSelection = items.any((item) => item.value == _usoCfdi)
            ? _usoCfdi
            : _selectDefault;
        return DropdownButtonFormField<String>(
          key: ValueKey(currentSelection),
          isExpanded: true,
          initialValue: currentSelection,
          items: items,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: _saving || !canUpdate
              ? null
              : (value) => setState(() => _usoCfdi = value ?? _selectDefault),
          validator: (value) =>
              _isSelectPlaceholder(value) ? 'Requerido' : null,
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => Text('Error: $e'),
    );
  }

  void _showMessage(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  DropdownMenuItem<T> _menuItem<T>(T value, String label, int index) {
    final bg = index.isEven ? Colors.grey.shade50 : Colors.transparent;
    return DropdownMenuItem<T>(
      value: value,
      child: Container(
        width: double.infinity,
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(label, style: const TextStyle(fontSize: 11)),
      ),
    );
  }

  void _applyCliente(FactClientShpModel cliente) {
    _razonCtrl.text = cliente.razonSocialReceptor;
    _rfcCtrl.text = cliente.rfcReceptor;
    _emailCtrl.text = cliente.emailReceptor;
    _domiCtrl.text = cliente.domicilio ?? '';
    _ncelCtrl.text = cliente.ncel ?? '';
    _aliasCtrl.text = cliente.optica ?? '';
    _creditoCtrl.text = cliente.lCred?.toString() ?? '';
    _codigoPostalCtrl.text = cliente.codigoPostalReceptor;
    _rfcEmisor = cliente.rfcEmisor;
    _usoCfdi = cliente.usoCfdi;
    _regimenFiscal = cliente.regimenFiscalReceptor.toInt();
  }

  void _clearSelection() {
    if (_saving) return;
    setState(() {
      _selectedClient = null;
      _razonCtrl.clear();
      _rfcCtrl.clear();
      _emailCtrl.clear();
      _domiCtrl.clear();
      _ncelCtrl.clear();
      _aliasCtrl.clear();
      _creditoCtrl.clear();
      _codigoPostalCtrl.clear();
      _rfcEmisor = _selectDefault;
      _usoCfdi = _selectDefault;
      _regimenFiscal = _regimenDefault;
    });
  }

  Future<void> _submit({
    required bool canUpdate,
    required FacturaClientesFilter filter,
  }) async {
    if (!canUpdate || _selectedClient == null) return;
    if (!_formKey.currentState!.validate()) return;

    final rfcEmisor = (_rfcEmisor ?? _selectDefault).trim();
    final usoCfdi = (_usoCfdi ?? _selectDefault).trim();
    final regimenFiscal = _regimenFiscal ?? _regimenDefault;

    if (_isSelectPlaceholder(rfcEmisor) ||
        _isSelectPlaceholder(usoCfdi) ||
        regimenFiscal <= 0) {
      _showMessage(
        'Completa los campos fiscales obligatorios antes de guardar.',
      );
      return;
    }

    setState(() => _saving = true);
    final payload = <String, dynamic>{
      'RAZONSOCIALRECEPTOR': _razonCtrl.text.trim().toUpperCase(),
      'RFCRECEPTOR': _rfcCtrl.text.trim().toUpperCase(),
      'EMAILRECEPTOR': _emailCtrl.text.trim(),
      'DOMI': _domiCtrl.text.trim().isEmpty ? null : _domiCtrl.text.trim(),
      'NCEL': _ncelCtrl.text.trim().isEmpty ? null : _ncelCtrl.text.trim(),
      'OPTICA': _aliasCtrl.text.trim().isEmpty
          ? null
          : _aliasCtrl.text.trim().toUpperCase(),
      'RFCEMISOR': rfcEmisor,
      'USOCFDI': usoCfdi,
      'CODIGOPOSTALRECEPTOR': _codigoPostalCtrl.text.trim().toUpperCase(),
      'REGIMENFISCALRECEPTOR': regimenFiscal,
    };
    if (widget.mostrarCredito) {
      final text = _creditoCtrl.text.trim();
      final credito = text.isEmpty ? null : double.parse(text);
      if (credito != _selectedClient!.lCred) payload['L_CRED'] = credito;
    }

    try {
      final idc = _selectedClient!.idc.toInt().toString();
      final updated = await ref
          .read(clientesApiProvider)
          .updateCliente(idc, payload, vista: _vista);
      setState(() {
        _selectedClient = updated;
        _applyCliente(updated);
      });
      _refreshClients(filter);
      _showMessage('Registro actualizado correctamente.');
    } catch (error) {
      final msg = apiErrorMessage(error, fallback: 'No se pudo guardar');
      _showMessage('Error al guardar: $msg');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _refreshClients(FacturaClientesFilter filter) {
    ref.invalidate(facturaClientesProvider(filter));
  }

  List<FactClientShpModel> _filter(List<FactClientShpModel> clientes) {
    final term = _searchCtrl.text.trim().toLowerCase();
    if (term.isEmpty) return clientes;
    return clientes.where((cliente) {
      switch (_searchBy) {
        case 'RFC':
          return cliente.rfcReceptor.toLowerCase().contains(term);
        case 'IDC':
          return cliente.idc.toString().toLowerCase().contains(term);
        case 'NOMBRE':
        default:
          return cliente.razonSocialReceptor.toLowerCase().contains(term);
      }
    }).toList();
  }

  bool _isSelectPlaceholder(String? value) {
    final normalized = (value ?? '').trim().toUpperCase();
    return normalized.isEmpty || normalized == _selectDefault;
  }

  String? _validateRfc(String? value) {
    final v = (value ?? '').trim().toUpperCase();
    if (v.isEmpty) return 'Requerido';
    if (v == 'XAXX010101000' || v == 'XEXX010101000') return null;
    final moral = RegExp(
      r'^[A-Z&Ñ]{3}\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])[A-Z0-9]{3}$',
    );
    final fisica = RegExp(
      r'^[A-Z&Ñ]{4}\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])[A-Z0-9]{3}$',
    );
    if (moral.hasMatch(v) || fisica.hasMatch(v)) return null;
    return 'RFC inválido';
  }

  String? _validateTelefono(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    if (v.length > 10) return 'Máximo 10 dígitos';
    return null;
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.searchBy,
    required this.onSearchByChanged,
    required this.onSearch,
    required this.onClear,
    required this.onRefresh,
    required this.branchDropdown,
  });

  final TextEditingController controller;
  final String searchBy;
  final ValueChanged<String> onSearchByChanged;
  final VoidCallback onSearch;
  final VoidCallback onClear;
  final VoidCallback onRefresh;
  final Widget branchDropdown;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            branchDropdown,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Buscar por:'),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: searchBy,
                  items: const [
                    DropdownMenuItem(value: 'NOMBRE', child: Text('NOMBRE')),
                    DropdownMenuItem(value: 'RFC', child: Text('RFC')),
                    DropdownMenuItem(value: 'IDC', child: Text('IDC')),
                  ],
                  onChanged: (value) => onSearchByChanged(value ?? 'NOMBRE'),
                ),
              ],
            ),
            SizedBox(
              width: 320,
              child: TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: 'Digite búsqueda',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => onSearch(),
              ),
            ),
            IconButton(
              onPressed: onSearch,
              icon: const Icon(Icons.search),
              tooltip: 'Buscar',
            ),
            IconButton(
              onPressed: onClear,
              icon: const Icon(Icons.clear),
              tooltip: 'Limpiar',
            ),
            IconButton(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refrescar',
            ),
          ],
        ),
      ),
    );
  }
}

class _FacturaClientesList extends StatelessWidget {
  const _FacturaClientesList({
    required this.clientes,
    required this.selected,
    required this.onSelect,
  });

  final List<FactClientShpModel> clientes;
  final FactClientShpModel? selected;
  final ValueChanged<FactClientShpModel> onSelect;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            color: Colors.grey.shade200,
            child: const Row(
              children: [
                SizedBox(
                  width: 70,
                  child: Text(
                    'SUC',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: Text(
                    'IDC',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'NOMBRE O RAZÓN SOCIAL',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: Text(
                    'RFC',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    'NCEL',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: clientes.length,
              itemBuilder: (_, index) {
                final cliente = clientes[index];
                final selectedRow = selected?.idc == cliente.idc;
                return InkWell(
                  onTap: () => onSelect(cliente),
                  child: Container(
                    color: selectedRow ? Colors.blue.shade50 : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 70, child: Text(cliente.suc ?? '-')),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 120,
                          child: Text(cliente.idc.toString()),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(cliente.razonSocialReceptor)),
                        SizedBox(width: 140, child: Text(cliente.rfcReceptor)),
                        SizedBox(width: 120, child: Text(cliente.ncel ?? '-')),
                      ],
                    ),
                  ),
                );
              },
              separatorBuilder: (context, index) => const Divider(height: 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 180,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
