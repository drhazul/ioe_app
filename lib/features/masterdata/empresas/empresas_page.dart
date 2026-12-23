import 'package:ioe_app/core/env.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'empresas_models.dart';
import 'empresas_providers.dart';
import '../../../core/auth/auth_controller.dart';

class EmpresasPage extends ConsumerWidget {
  const EmpresasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empresasAsync = ref.watch(empresasListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Empresas'),
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(empresasListProvider),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refrescar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/masterdata/empresas/new'),
        child: const Icon(Icons.add),
      ),
      body: empresasAsync.when(
        data: (items) => _EmpresasList(
          items: items,
          ref: ref,
          isAdmin: ref.watch(authControllerProvider).roleId == 1,
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _EmpresasList extends StatelessWidget {
  const _EmpresasList({
    required this.items,
    required this.ref,
    required this.isAdmin,
  });

  final List<EmpresaModel> items;
  final WidgetRef ref;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(child: Text('No hay empresas registradas.'));
    }

    final sorted = [...items]
      ..sort((a, b) => a.razonSocial.compareTo(b.razonSocial));

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: sorted.length,
      itemBuilder: (context, index) {
        final item = sorted[index];
        final subtitle = <String>[
          item.correo,
          if ((item.rfc ?? '').isNotEmpty) 'RFC: ${item.rfc}',
          if ((item.telefono ?? '').isNotEmpty) 'Tel: ${item.telefono}',
        ].join('  |  ');

        return Card(
          child: ListTile(
            leading: const Icon(Icons.business),
            title: Text(item.razonSocial),
            subtitle: Text(subtitle),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isAdmin && Env.developmentBusinessEnabled)
                  IconButton(
                    icon: const Icon(Icons.settings_outlined),
                    tooltip: 'Configuración de empresa',
                    onPressed: () => context.go(
                      '/masterdata/empresas/${item.idempresa}/configuracion',
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  tooltip: 'Editar',
                  onPressed: () =>
                      context.go('/masterdata/empresas/${item.idempresa}'),
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  tooltip: 'Eliminar',
                  onPressed: () => _confirmDelete(context, item),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, EmpresaModel item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar empresa'),
        content: Text('¿Seguro de eliminar ${item.razonSocial}?'),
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
      await ref.read(empresasApiProvider).deleteEmpresa(item.idempresa);
      ref.invalidate(empresasListProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Empresa eliminada')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al eliminar: $e')));
    }
  }
}
