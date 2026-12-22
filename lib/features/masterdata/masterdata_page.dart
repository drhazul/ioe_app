import 'package:ioe_app/core/env.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/dio_provider.dart';
import 'users/users_providers.dart';

final masterDataTotalProvider = FutureProvider.autoDispose<bool>((ref) async {
  if (!ref.watch(authControllerProvider).isAuthenticated) return false;
  final response = await ref.watch(dioProvider).get('/me/front-menu');
  final data = response.data;
  return data is Map && data['accesoTotal'] == true;
});

class TotalAccessPage extends ConsumerWidget {
  const TotalAccessPage(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(masterDataTotalProvider);
    if (!total.isLoading && !total.hasError && total.asData?.value == true) {
      return child;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Datos Maestros')),
      body: Center(
        child: total.when(
          skipLoadingOnRefresh: false,
          data: (_) => const Text('Se requiere acceso total.'),
          loading: () => const CircularProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(masterDataTotalProvider),
            child: const Text('Reintentar verificación de acceso'),
          ),
        ),
      ),
    );
  }
}

class MasterDataPage extends ConsumerWidget {
  const MasterDataPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(usersAdminCapabilityProvider).valueOrNull == true;
    final total = ref.watch(masterDataTotalProvider).asData?.value == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Datos Maestros')),
      body: ListView(
        children: [
          if (total)
            ListTile(
              title: const Text('Accesos'),
              onTap: () => context.go('/masterdata/access'),
            ),
          if (total)
            ListTile(
              title: const Text('Roles'),
              onTap: () => context.go('/masterdata/roles'),
            ),
          ListTile(
            title: const Text('Departamentos'),
            onTap: () => context.go('/masterdata/deptos'),
          ),
          if (total)
            ListTile(
              title: const Text('Usuarios'),
              onTap: () => context.go('/masterdata/users'),
            ),
          if (total)
            ListTile(
              title: const Text('Empresas'),
              onTap: () => context.go('/masterdata/empresas'),
            ),
          if (isAdmin && Env.developmentBusinessEnabled)
            ListTile(
              title: const Text('Entidades fiscales y sucursales'),
              onTap: () => context.go('/masterdata/entidades-fiscales'),
            ),
          if (total)
            ListTile(
              title: const Text('Acceso por sucursal'),
              onTap: () => context.go('/masterdata/access-reg-suc'),
            ),
          if (total)
            ListTile(
              title: const Text('Compartir colaboradores entre sucursales'),
              onTap: () => context.go('/masterdata/access/suc-colab-acceso'),
            ),
          if (total)
            ListTile(
              title: const Text('Puestos (usa Roles)'),
              onTap: () => context.go('/masterdata/roles'),
            ),
          if (total) ...[
            ListTile(
              title: const Text('Catálogo de Cuentas'),
              onTap: () => context.go('/masterdata/cat-ctas'),
            ),
            ListTile(
              title: const Text('Visibilidad de estados de órdenes de trabajo'),
              onTap: () => context.go('/masterdata/ord-flujo-vis'),
            ),
          ],
          if (total)
            ListTile(
              title: const Text('Formas de pago (DAT_FORM)'),
              onTap: () => context.go('/masterdata/dat-form'),
            ),
          if (total)
            ListTile(
              title: const Text('Datos Maestros (Empresa y Reglas)'),
              onTap: () => context.go('/masterdata/datos-maestros'),
            ),
          if (isAdmin)
            ListTile(
              title: const Text('Parámetros de sesión'),
              onTap: () => context.go('/masterdata/parametros'),
            ),
        ],
      ),
    );
  }
}
