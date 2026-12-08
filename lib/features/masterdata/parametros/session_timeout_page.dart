import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'session_timeout_api.dart';

class SessionTimeoutPage extends ConsumerStatefulWidget {
  const SessionTimeoutPage({super.key});

  @override
  ConsumerState<SessionTimeoutPage> createState() =>
      _SessionTimeoutPageState();
}

class _SessionTimeoutPageState extends ConsumerState<SessionTimeoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _durationController = TextEditingController();
  late final SessionTimeoutApi _api;
  bool _enabled = true;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _updatedAtUtc;

  @override
  void initState() {
    super.initState();
    _api = SessionTimeoutApi(ref.read(dioProvider));
    _load();
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final config = await _api.fetchGlobal();
      if (!mounted) return;
      setState(() {
        _enabled = config.enabled;
        _durationController.text = config.durationMinutes.toString();
        _updatedAtUtc = config.updatedAtUtc;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los parámetros. Verifica conexión y permisos.';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final duration = int.parse(_durationController.text.trim());
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final config = await _api.updateGlobal(
        enabled: _enabled,
        durationMinutes: duration,
      );
      await ref
          .read(authControllerProvider.notifier)
          .refreshSessionPolicy();
      if (!mounted) return;
      setState(() {
        _enabled = config.enabled;
        _durationController.text = config.durationMinutes.toString();
        _updatedAtUtc = config.updatedAtUtc;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Parámetros guardados')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron guardar los parámetros. Verifica conexión y permisos.';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parámetros de sesión')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_error!),
                      ),
                    ),
                  Card(
                    child: Form(
                      key: _formKey,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Alcance Global',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Habilitar tiempo de espera'),
                              subtitle: const Text(
                                'Cierra sesión después del periodo sin actividad.',
                              ),
                              value: _enabled,
                              onChanged: _saving
                                  ? null
                                  : (value) =>
                                        setState(() => _enabled = value),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _durationController,
                              enabled: !_saving,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Duración',
                                suffixText: 'minutos',
                                helperText: 'Rango permitido: 1 a 1440 minutos',
                              ),
                              validator: (value) {
                                final minutes = int.tryParse(
                                  (value ?? '').trim(),
                                );
                                if (minutes == null ||
                                    minutes < 1 ||
                                    minutes > 1440) {
                                  return 'Indica un entero entre 1 y 1440';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Al deshabilitarlo, siguen vigentes los vencimientos absolutos de JWT y refresh.',
                            ),
                            if (_updatedAtUtc != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Actualizado (UTC): $_updatedAtUtc',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: const Text('Guardar'),
                            ),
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
}
