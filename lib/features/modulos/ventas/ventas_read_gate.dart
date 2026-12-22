import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';

import 'ventas_providers.dart';

Widget _messagePage(BuildContext context, Widget body) => Scaffold(
  appBar: AppBar(
    leading: IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Volver',
      onPressed: () {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          context.go('/');
        }
      },
    ),
  ),
  body: Center(child: body),
);

class VentasReadGate extends ConsumerWidget {
  const VentasReadGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(
      authControllerProvider.select(
        (auth) => (
          auth.isAuthenticated,
          auth.userId,
          auth.username,
          auth.roleId,
          auth.suc,
        ),
      ),
    );
    final permission = ref.watch(ventasCrudPermissionProvider);
    if (!identity.$1) {
      return _messagePage(context, const Text('Sesión no disponible.'));
    }
    if (permission.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (permission.hasError) {
      return _messagePage(
        context,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No se pudieron cargar los permisos de ventas.'),
            TextButton(
              onPressed: () => ref.invalidate(ventasCrudPermissionProvider),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }
    if (permission.asData?.value.canRead != true) {
      return _messagePage(
        context,
        const Text('No tienes permiso de lectura para ventas.'),
      );
    }
    return KeyedSubtree(key: ValueKey(identity), child: child);
  }
}
