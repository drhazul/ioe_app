import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'deptos_models.dart';
import 'deptos_providers.dart';

class DeptosPage extends ConsumerWidget {
  const DeptosPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissionsAsync = ref.watch(deptosCrudPermissionProvider);

    return permissionsAsync.when(
      loading: () => const _DeptosScaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => _DeptosScaffold(
        body: Center(child: Text('No se pudieron validar permisos: $error')),
      ),
      data: (permissions) {
        final deptosAsync = permissions.canRead
            ? ref.watch(adminDeptosListProvider)
            : null;
        return _DeptosScaffold(
          canCreate: permissions.canCreate,
          canRead: permissions.canRead,
          onRefresh: permissions.canRead
              ? () {
                  ref.invalidate(adminDeptosListProvider);
                  ref.invalidate(deptosListProvider);
                }
              : null,
          body: !permissions.canRead
              ? const Center(
                  child: Text(
                    'No tienes permiso de lectura para departamentos.',
                  ),
                )
              : deptosAsync!.when(
                  data: (deptos) => RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(adminDeptosListProvider);
                      await ref.read(adminDeptosListProvider.future);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: deptos.length,
                      itemBuilder: (_, index) => _DeptoTile(
                        depto: deptos[index],
                        ref: ref,
                        canUpdate: permissions.canUpdate,
                        canDelete: permissions.canDelete,
                        onDeleted: () {
                          ref.invalidate(adminDeptosListProvider);
                          ref.invalidate(deptosListProvider);
                        },
                      ),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                    ),
                  ),
                  error: (error, _) => Center(child: Text('Error: $error')),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}

class _DeptosScaffold extends StatelessWidget {
  const _DeptosScaffold({
    required this.body,
    this.canRead = false,
    this.canCreate = false,
    this.onRefresh,
  });

  final Widget body;
  final bool canRead;
  final bool canCreate;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departamentos'),
        actions: [
          if (canRead && onRefresh != null)
            IconButton(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refrescar',
            ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton(
              onPressed: () => context.go('/masterdata/deptos/new'),
              child: const Icon(Icons.add),
            )
          : null,
      body: body,
    );
  }
}

class _DeptoTile extends StatelessWidget {
  const _DeptoTile({
    required this.depto,
    required this.ref,
    required this.canUpdate,
    required this.canDelete,
    required this.onDeleted,
  });

  final DeptoModel depto;
  final WidgetRef ref;
  final bool canUpdate;
  final bool canDelete;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (canUpdate)
        IconButton(
          icon: const Icon(Icons.edit),
          tooltip: 'Editar departamento',
          onPressed: () => context.go('/masterdata/deptos/${depto.id}'),
        ),
      if (canDelete)
        IconButton(
          icon: const Icon(Icons.delete),
          tooltip: 'Eliminar departamento',
          onPressed: () => _confirmDelete(context),
        ),
    ];

    return Card(
      child: ListTile(
        title: Text(depto.nombre),
        leading: Icon(
          depto.activo ? Icons.check_circle : Icons.cancel,
          color: depto.activo ? Colors.green : Colors.red,
        ),
        trailing: actions.isEmpty
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: actions),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar departamento'),
        content: Text('¿Seguro de eliminar ${depto.nombre}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(deptosApiProvider).deleteAdminDepto(depto.id);
      onDeleted();
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Departamento eliminado')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al eliminar: $error')));
    }
  }
}
