import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void listenForPermissionReload<T>(
  WidgetRef ref,
  ProviderListenable<AsyncValue<T>> provider,
  VoidCallback onReload,
) {
  ref.listen<AsyncValue<T>>(provider, (previous, next) {
    if (previous != null && next.isLoading) {
      final context = ref.context;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) onReload();
      });
    }
  });
}
