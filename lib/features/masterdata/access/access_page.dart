import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../masterdata_page.dart';

class AccessPage extends ConsumerWidget {
  const AccessPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(masterDataTotalProvider).asData?.value == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Accesos')),
      body: ListView(
        children: [
          ListTile(
            title: const Text('Módulos (Backend)'),
            onTap: () => context.go('/masterdata/access/modulos-back'),
          ),
          ListTile(
            title: const Text('Grupos de módulos (Backend)'),
            onTap: () => context.go('/masterdata/access/grupos-back'),
          ),
          const Divider(height: 24),
          ListTile(
            title: const Text('Módulos (Front)'),
            onTap: () => context.go('/masterdata/access/mod-front'),
          ),
          ListTile(
            title: const Text('Grupos (Front)'),
            onTap: () => context.go('/masterdata/access/grupos-front'),
          ),
          ListTile(
            title: const Text('Enrolamiento Rol → Grupo Front'),
            onTap: () => context.go('/masterdata/access/enrolamiento-front'),
          ),
          ListTile(
            title: const Text('Enrolamiento Usuario → Grupo Front'),
            onTap: () =>
                context.go('/masterdata/access/enrolamiento-front-usr'),
          ),
          if (total)
            ListTile(
              title: const Text('Compartir colaboradores entre sucursales'),
              onTap: () => context.go('/masterdata/access/suc-colab-acceso'),
            ),
        ],
      ),
    );
  }
}
