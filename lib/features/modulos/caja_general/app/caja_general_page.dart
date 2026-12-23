import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_providers.dart';
import 'package:ioe_app/features/masterdata/users/users_models.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';

import 'caja_general_models.dart';
import 'caja_general_providers.dart';

class CajaGeneralPage extends ConsumerStatefulWidget {
  const CajaGeneralPage({super.key});

  @override
  ConsumerState<CajaGeneralPage> createState() => _CajaGeneralPageState();
}

class _CajaGeneralPageState extends ConsumerState<CajaGeneralPage> {
  late DateTime _fecha;
  static const _operationTipo = 'GLOBAL';
  String _suc = '';
  bool _isAdmin = false;
  bool _isJefeContabilidad = false;
  String? _tokenOpv;
  String? _tokenUsername;
  String? _selectedOpv;
  bool _contextReady = false;

  bool get _canSelectSucursal => _isAdmin || _isJefeContabilidad;
  bool get _canSelectOpv => !_isJefeContabilidad;
  bool get _canOpenEntregaOpv => !_isJefeContabilidad;
  String get _introText {
    if (_isJefeContabilidad) {
      return 'Seleccione sucursal y fecha. OPV y entrega OPV bloqueados por rol.';
    }
    if (_canSelectSucursal) {
      return 'Seleccione sucursal, OPV y fecha.';
    }
    return 'La sucursal se toma del usuario logueado. Seleccione OPV y fecha.';
  }

  @override
  void initState() {
    super.initState();
    final filtros = ref.read(cajaGeneralFiltrosProvider);
    _fecha = filtros.fecha;
    final opv = filtros.opv.trim().toUpperCase();
    _selectedOpv = opv.isEmpty ? null : opv;
    _loadUserContext();
  }

  @override
  Widget build(BuildContext context) {
    if (!_contextReady) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final usersAsync = ref.watch(usersListProvider);
    final sucursalesAsync = _canSelectSucursal
        ? ref.watch(sucursalesListProvider)
        : const AsyncData<List<SucursalModel>>(<SucursalModel>[]);

    final loadingUsers = usersAsync.isLoading;
    final loadingSucursales = _canSelectSucursal && sucursalesAsync.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caja General'),
      ),
      body: (loadingUsers || loadingSucursales)
          ? const Center(child: CircularProgressIndicator())
          : _buildReadyBody(usersAsync, sucursalesAsync),
    );
  }

  Widget _buildReadyBody(
    AsyncValue<List<UserModel>> usersAsync,
    AsyncValue<List<SucursalModel>> sucursalesAsync,
  ) {
    final sucursalesError = _canSelectSucursal ? sucursalesAsync.asError?.error : null;
    final sucursales = _canSelectSucursal
        ? (sucursalesAsync.asData?.value ?? const <SucursalModel>[])
        : const <SucursalModel>[];
    final sucursalesOptions = _buildSucursalOptions(sucursales);
    final suc = _resolveSucursalSelection(sucursales);
    final sucReady = _canSelectSucursal
        ? sucursalesError == null &&
            sucursalesOptions.isNotEmpty &&
            suc.trim().isNotEmpty
        : suc.trim().isNotEmpty;

    if (usersAsync.hasError) {
      final blockedOpvField = TextFormField(
        enabled: false,
        initialValue: '',
        decoration: const InputDecoration(
          labelText: 'OPV',
          border: OutlineInputBorder(),
          isDense: true,
          helperText: 'Bloqueado para rol JEFE DE CONTABILIDAD.',
        ),
      );
      return _buildLayout(
        introText: _introText,
        sucField: _buildSucursalField(
          sucursales: sucursales,
          selectedSuc: suc,
          loadError: sucursalesError,
        ),
        sucReady: sucReady,
        opvField: _canSelectOpv
            ? TextFormField(
                enabled: false,
                initialValue: '',
                decoration: InputDecoration(
                  labelText: 'OPV',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  helperText: 'No se pudieron cargar OPV: ${usersAsync.error}',
                ),
              )
            : blockedOpvField,
        selectedOpv: null,
        canOpenEntregaOpv: _canOpenEntregaOpv,
      );
    }

    final users = usersAsync.asData?.value ?? const <UserModel>[];
    _syncRoleFlags(users);

    final options = _canSelectOpv ? _buildOpvOptions(users, suc) : const <_OpvOption>[];
    final selectedOpv = _canSelectOpv ? _resolveSelectedOpv(options) : null;

    if (_canSelectOpv && selectedOpv != _selectedOpv) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _selectedOpv = selectedOpv);
        _saveFiltros(opv: selectedOpv ?? '', suc: suc);
      });
    }

    final opvField = _canSelectOpv
        ? (options.isEmpty
            ? TextFormField(
                enabled: false,
                initialValue: '',
                decoration: const InputDecoration(
                  labelText: 'OPV',
                  border: OutlineInputBorder(),
                  isDense: true,
                  helperText:
                      'No hay usuarios OPV/SUPERVISOR activos en la sucursal seleccionada.',
                ),
              )
            : DropdownButtonFormField<String>(
                key: ValueKey(
                  'cg-opv-$suc-${selectedOpv ?? ''}-$options.length',
                ),
                initialValue: selectedOpv,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'OPV',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: options
                    .map(
                      (option) => DropdownMenuItem<String>(
                        value: option.opv,
                        child: Text(option.label),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedOpv = value);
                  _saveFiltros(opv: value, suc: suc);
                },
              ))
        : TextFormField(
            enabled: false,
            initialValue: '',
            decoration: const InputDecoration(
              labelText: 'OPV',
              border: OutlineInputBorder(),
              isDense: true,
              helperText: 'Bloqueado para rol JEFE DE CONTABILIDAD.',
            ),
          );

    return _buildLayout(
      introText: _introText,
      sucField: _buildSucursalField(
        sucursales: sucursales,
        selectedSuc: suc,
        loadError: sucursalesError,
      ),
      sucReady: sucReady,
      opvField: opvField,
      selectedOpv: selectedOpv,
      canOpenEntregaOpv: _canOpenEntregaOpv,
    );
  }

  Widget _buildSucursalField({
    required List<SucursalModel> sucursales,
    required String selectedSuc,
    required Object? loadError,
  }) {
    if (!_canSelectSucursal) {
      return TextFormField(
        enabled: false,
        initialValue: selectedSuc,
        decoration: const InputDecoration(
          labelText: 'Sucursal (SUC)',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      );
    }

    if (loadError != null) {
      return TextFormField(
        enabled: false,
        initialValue: selectedSuc,
        decoration: InputDecoration(
          labelText: 'Sucursal (SUC)',
          border: const OutlineInputBorder(),
          isDense: true,
          helperText: 'No se pudieron cargar sucursales: $loadError',
        ),
      );
    }

    final options = _buildSucursalOptions(sucursales);
    if (options.isEmpty) {
      return TextFormField(
        enabled: false,
        initialValue: selectedSuc,
        decoration: const InputDecoration(
          labelText: 'Sucursal (SUC)',
          border: OutlineInputBorder(),
          isDense: true,
          helperText: 'No hay sucursales disponibles en DAT_SUC.',
        ),
      );
    }

    final resolved = options.any((item) => item.suc == selectedSuc)
        ? selectedSuc
        : options.first.suc;

    return DropdownButtonFormField<String>(
      key: ValueKey('cg-suc-$resolved-${options.length}'),
      initialValue: resolved,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Sucursal (SUC)',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      items: options
          .map(
            (option) => DropdownMenuItem<String>(
              value: option.suc,
              child: Text(option.label),
            ),
          )
          .toList(growable: false),
      onChanged: (value) {
        if (value == null) return;
        if (value == _suc) return;
        setState(() {
          _suc = value;
          _selectedOpv = null;
        });
        _saveFiltros(opv: '', suc: value);
      },
    );
  }

  String _resolveSucursalSelection(List<SucursalModel> sucursales) {
    final current = _suc.trim().toUpperCase();
    if (!_canSelectSucursal) return current;

    final options = _buildSucursalOptions(sucursales);
    if (options.isEmpty) return current;
    if (options.any((item) => item.suc == current)) return current;

    final fallback = options.first.suc;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _suc = fallback;
        _selectedOpv = null;
      });
      _saveFiltros(opv: '', suc: fallback);
    });
    return fallback;
  }

  List<_SucursalOption> _buildSucursalOptions(List<SucursalModel> sucursales) {
    final options = <_SucursalOption>[];
    for (final sucursal in sucursales) {
      final suc = sucursal.suc.trim().toUpperCase();
      if (suc.isEmpty) continue;
      final desc = (sucursal.desc ?? '').trim();
      final label = desc.isEmpty ? suc : '$suc - $desc';
      options.add(_SucursalOption(suc: suc, label: label));
    }
    options.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return options;
  }

  Widget _buildLayout({
    required String introText,
    required Widget sucField,
    required bool sucReady,
    required Widget opvField,
    required String? selectedOpv,
    required bool canOpenEntregaOpv,
  }) {
    final opvReady = (selectedOpv ?? '').trim().isNotEmpty;
    final entregaReady = canOpenEntregaOpv && sucReady && opvReady;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Entrega de Caja General',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(introText),
        const SizedBox(height: 14),
        sucField,
        if (!sucReady) ...[
          const SizedBox(height: 6),
          Text(
            _canSelectSucursal
                ? 'No se pudo resolver una sucursal disponible desde DAT_SUC.'
                : 'No se pudo resolver la sucursal del usuario autenticado.',
            style: TextStyle(color: Colors.red),
          ),
        ],
        const SizedBox(height: 10),
        opvField,
        const SizedBox(height: 10),
        InkWell(
          onTap: _pickFecha,
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Fecha',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            child: Text(_formatDate(_fecha)),
          ),
        ),
        const SizedBox(height: 10),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: !entregaReady
                  ? null
                  : () => _goEntregaOpv(selectedOpv),
              icon: const Icon(Icons.point_of_sale),
              label: const Text('Entrega de OPV'),
            ),
            OutlinedButton.icon(
              onPressed: sucReady ? _goResumenGlobal : null,
              icon: const Icon(Icons.query_stats),
              label: const Text('Resumen Global Dia'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _loadUserContext() async {
    final storage = ref.read(storageProvider);
    final token = await storage.getAccessToken();

    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() => _contextReady = true);
      return;
    }

    final payload = _decodeJwt(token);
    if (!mounted) return;

    final suc = (payload['suc'] ?? payload['SUC'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    final username = (payload['username'] ?? payload['USERNAME'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    final roleCode = (payload['roleCode'] ??
            payload['ROLECODE'] ??
            payload['rolCodigo'] ??
            payload['ROLCODIGO'] ??
            '')
        .toString()
        .trim()
        .toUpperCase();
    final roleName = (payload['roleName'] ??
            payload['ROLENAME'] ??
            payload['rolNombre'] ??
            payload['ROLNOMBRE'] ??
            payload['role'] ??
            payload['ROLE'] ??
            '')
        .toString()
        .trim()
        .toUpperCase();
    final roleId = int.tryParse(
      (payload['roleId'] ?? payload['ROLEID'] ?? payload['IDROL'] ?? '')
          .toString()
          .trim(),
    );
    final isAdmin = roleId == 1 || username == 'ADMIN';
    final isJefeContabilidad = _isJefeContabilidadRole('$roleCode $roleName');
    final tokenOpv = (payload['opv'] ?? payload['OPV'] ?? payload['username'] ?? '')
        .toString()
        .trim()
        .toUpperCase();

    setState(() {
      _suc = suc;
      _isAdmin = isAdmin;
      _isJefeContabilidad = isJefeContabilidad;
      _tokenUsername = username;
      _tokenOpv = tokenOpv.isEmpty ? null : tokenOpv;
      if (!_isJefeContabilidad &&
          (_selectedOpv ?? '').trim().isEmpty &&
          (_tokenOpv ?? '').trim().isNotEmpty) {
        _selectedOpv = _tokenOpv;
      } else if (_isJefeContabilidad) {
        _selectedOpv = null;
      }
      _contextReady = true;
    });
    _saveFiltros(opv: _isJefeContabilidad ? '' : (_selectedOpv ?? ''), suc: suc);
  }

  void _syncRoleFlags(List<UserModel> users) {
    final username = (_tokenUsername ?? '').trim().toUpperCase();
    if (username.isEmpty || users.isEmpty) return;

    UserModel? currentUser;
    for (final user in users) {
      if (user.username.trim().toUpperCase() == username) {
        currentUser = user;
        break;
      }
    }
    if (currentUser == null) return;

    final roleText =
        '${currentUser.rolCodigo ?? ''} ${currentUser.rolNombre ?? ''}'.trim();
    final isJefeByUser = _isJefeContabilidadRole(roleText);
    if (isJefeByUser == _isJefeContabilidad) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _isJefeContabilidad = isJefeByUser;
        if (_isJefeContabilidad) {
          _selectedOpv = null;
        }
      });
      if (_isJefeContabilidad) {
        _saveFiltros(opv: '', suc: _suc);
      }
    });
  }

  bool _isJefeContabilidadRole(String rawRole) {
    final role = rawRole.trim().toUpperCase();
    if (role.isEmpty) return false;
    return role.contains('JEFE DE CONTABIL') ||
        role.contains('JEFE CONTABIL') ||
        role.contains('JEFECONTABIL') ||
        role.contains('JEF_CONTA') ||
        role.contains('JEFCONTA');
  }

  List<_OpvOption> _buildOpvOptions(List<UserModel> users, String suc) {
    final sucNorm = suc.trim().toUpperCase();
    if (sucNorm.isEmpty) return const [];

    final map = <String, _OpvOption>{};
    for (final user in users) {
      final userSuc = (user.suc ?? '').trim().toUpperCase();
      if (userSuc != sucNorm) continue;
      if (!_isOpvOrSupervisor(user)) continue;
      if (!_isActivo(user)) continue;

      final opv = user.username.trim().toUpperCase();
      if (opv.isEmpty || map.containsKey(opv)) continue;

      final display = user.displayName.trim();
      final role = _roleLabel(user);
      final label = display.isEmpty || display.toUpperCase() == opv
          ? '$opv · $role'
          : '$opv - $display · $role';

      map[opv] = _OpvOption(opv: opv, label: label);
    }

    final options = map.values.toList(growable: false);
    options.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return options;
  }

  String? _resolveSelectedOpv(List<_OpvOption> options) {
    final selected = (_selectedOpv ?? '').trim().toUpperCase();
    if (selected.isNotEmpty && options.any((item) => item.opv == selected)) {
      return selected;
    }

    final tokenOpv = (_tokenOpv ?? '').trim().toUpperCase();
    if (tokenOpv.isNotEmpty && options.any((item) => item.opv == tokenOpv)) {
      return tokenOpv;
    }

    if (options.isNotEmpty) return options.first.opv;
    return null;
  }

  bool _isOpvOrSupervisor(UserModel user) {
    final normalizedRole =
        '${user.rolCodigo ?? ''} ${user.rolNombre ?? ''}'.trim().toUpperCase();
    if (normalizedRole.isEmpty) return false;
    return normalizedRole.contains('OPV') ||
        normalizedRole.contains('SUPERVISOR') ||
        normalizedRole.contains('SUPERPV');
  }

  bool _isActivo(UserModel user) {
    final estatus = user.estatus.trim().toUpperCase();
    if (estatus.isEmpty) return true;
    return estatus == 'ACTIVO' ||
        estatus == 'A' ||
        estatus == '1' ||
        estatus == 'TRUE';
  }

  String _roleLabel(UserModel user) {
    final code = (user.rolCodigo ?? '').trim();
    final name = (user.rolNombre ?? '').trim();
    if (name.isNotEmpty &&
        code.isNotEmpty &&
        name.toUpperCase() != code.toUpperCase()) {
      return '$code/$name';
    }
    final value = name.isNotEmpty ? name : code;
    return value.isEmpty ? 'ROL' : value.toUpperCase();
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

  Future<void> _pickFecha() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Fecha de operación',
    );
    if (!mounted) return;
    if (picked == null) return;
    setState(() {
      _fecha = DateTime(picked.year, picked.month, picked.day);
    });
    _saveFiltros(opv: _selectedOpv ?? '');
  }

  void _goEntregaOpv(String? selectedOpv) {
    final suc = _suc.trim().toUpperCase();
    final opv = (selectedOpv ?? '').trim().toUpperCase();
    if (suc.isEmpty || opv.isEmpty) {
      _showMessage('No se pudo resolver sucursal u OPV para preparar entrega.');
      return;
    }
    _saveFiltros(opv: opv);
    context.go(
      '/caja-general/opv'
      '?suc=$suc'
      '&opv=$opv'
      '&fcn=${_formatDate(_fecha)}'
      '&tipo=$_operationTipo',
    );
  }

  void _goResumenGlobal() {
    final suc = _suc.trim().toUpperCase();
    if (suc.isEmpty) {
      _showMessage('No se pudo resolver la sucursal del usuario.');
      return;
    }
    _saveFiltros(opv: _selectedOpv ?? '');
    context.go(
      '/caja-general/global'
      '?suc=$suc'
      '&fcn=${_formatDate(_fecha)}'
      '&tipo=$_operationTipo',
    );
  }

  void _saveFiltros({required String opv, String? suc}) {
    final resolvedSuc = (suc ?? _suc).trim().toUpperCase();
    ref.read(cajaGeneralFiltrosProvider.notifier).state = CajaGeneralFiltros(
          suc: resolvedSuc,
          fecha: _fecha,
          opv: opv,
          tipo: _operationTipo,
        );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class _OpvOption {
  const _OpvOption({
    required this.opv,
    required this.label,
  });

  final String opv;
  final String label;
}

class _SucursalOption {
  const _SucursalOption({
    required this.suc,
    required this.label,
  });

  final String suc;
  final String label;
}
