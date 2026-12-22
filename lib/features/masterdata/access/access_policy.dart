import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../masterdata_page.dart';
import '../../../core/auth/auth_controller.dart';
import '../users/users_providers.dart';

class AdminCapabilityPage extends ConsumerWidget {
  const AdminCapabilityPage(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capability = ref.watch(usersAdminCapabilityProvider);
    if (capability.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (capability.hasError) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(usersAdminCapabilityProvider),
            child: const Text('Reintentar verificación de acceso'),
          ),
        ),
      );
    }
    if (capability.valueOrNull != true) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Acceso exclusivo de ADMIN.')),
      );
    }
    return child;
  }
}

class AccessConfigPage extends ConsumerWidget {
  const AccessConfigPage(this.child, {super.key, this.write = false});
  final Widget child;
  final bool write;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TotalAccessPage(
      Consumer(
        builder: (context, ref, _) {
          final identity = ref.watch(
            authControllerProvider.select(
              (a) => (a.isAuthenticated, a.userId, a.username, a.roleId, a.suc),
            ),
          );
          final capability = ref.watch(usersAdminCapabilityProvider);
          if (capability.isLoading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final admin =
              !capability.hasError && capability.asData?.value == true;
          if (write && !admin) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(
                child: Text('Solo ADMIN puede modificar accesos.'),
              ),
            );
          }
          return KeyedSubtree(key: ValueKey((identity, admin)), child: child);
        },
      ),
    );
  }
}

bool canWriteAccess(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  final capability = container.read(usersAdminCapabilityProvider);
  final total = container.read(masterDataTotalProvider);
  return !capability.isLoading &&
      !capability.hasError &&
      capability.asData?.value == true &&
      !total.isLoading &&
      !total.hasError &&
      total.asData?.value == true;
}
