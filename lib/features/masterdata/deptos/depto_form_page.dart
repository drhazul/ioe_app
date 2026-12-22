import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'deptos_providers.dart';

class DeptoFormPage extends ConsumerWidget {
  const DeptoFormPage({super.key, this.deptoId});

  final int? deptoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissionsAsync = ref.watch(deptosCrudPermissionProvider);
    return permissionsAsync.when(
      loading: () => _formScaffold(
        title: _title,
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => _formScaffold(
        title: _title,
        body: Center(child: Text('No se pudieron validar permisos: $error')),
      ),
      data: (permissions) {
        final allowed = deptoId == null
            ? permissions.canCreate
            : permissions.canRead && permissions.canUpdate;
        if (!allowed) {
          return _formScaffold(
            title: _title,
            body: const Center(
              child: Text('No tienes permiso para esta operación.'),
            ),
          );
        }
        return _DeptoFormEditor(
          deptoId: deptoId,
          canCreate: permissions.canCreate,
          canUpdate: permissions.canUpdate,
        );
      },
    );
  }

  String get _title =>
      deptoId == null ? 'Nuevo departamento' : 'Editar departamento';

  Widget _formScaffold({required String title, required Widget body}) =>
      Scaffold(
        appBar: AppBar(title: Text(title)),
        body: body,
      );
}

class _DeptoFormEditor extends ConsumerStatefulWidget {
  const _DeptoFormEditor({
    required this.deptoId,
    required this.canCreate,
    required this.canUpdate,
  });

  final int? deptoId;
  final bool canCreate;
  final bool canUpdate;

  @override
  ConsumerState<_DeptoFormEditor> createState() => _DeptoFormEditorState();
}

class _DeptoFormEditorState extends ConsumerState<_DeptoFormEditor> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  bool _activo = true;
  bool _saving = false;
  late final Future<void> _loader;

  @override
  void initState() {
    super.initState();
    _loader = _bootstrap();
  }

  Future<void> _bootstrap() async {
    final id = widget.deptoId;
    if (id == null) return;
    final depto = await ref.read(adminDeptoProvider(id).future);
    _nombreCtrl.text = depto.nombre;
    _activo = depto.activo;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final isCreate = widget.deptoId == null;
    if ((isCreate && !widget.canCreate) ||
        (!isCreate && !widget.canUpdate) ||
        !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);

    final payload = {'NOMBRE': _nombreCtrl.text.trim(), 'ACTIVO': _activo};

    try {
      if (isCreate) {
        await ref.read(deptosApiProvider).createAdminDepto(payload);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Departamento creado')));
      } else {
        await ref
            .read(deptosApiProvider)
            .updateAdminDepto(widget.deptoId!, payload);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Departamento actualizado')),
        );
      }
      ref.invalidate(adminDeptosListProvider);
      ref.invalidate(deptosListProvider);
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error al guardar: $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.deptoId == null ? 'Nuevo departamento' : 'Editar departamento',
        ),
      ),
      body: FutureBuilder<void>(
        future: _loader,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nombreCtrl,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    enabled: !_saving,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Requerido'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Activo'),
                    value: _activo,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _activo = value),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save),
                      label: Text(_saving ? 'Guardando...' : 'Guardar'),
                      onPressed: _saving ? null : _submit,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
