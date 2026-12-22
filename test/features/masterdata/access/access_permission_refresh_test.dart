import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_permission_refresh.dart';

final _permissionProvider = FutureProvider.autoDispose<int>((ref) async => 1);

void main() {
  testWidgets('recarga alcance al invalidar permiso efectivo', (tester) async {
    var reloads = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            listenForPermissionReload(
              ref,
              _permissionProvider,
              () => reloads++,
            );
            final permission = ref.watch(_permissionProvider).valueOrNull;
            return MaterialApp(home: Text('$permission'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(tester.element(find.text('1')));
    container.invalidate(_permissionProvider);
    await tester.pump();
    await tester.pump();

    expect(reloads, 1);
  });

  testWidgets('no ejecuta recarga si widget se desmonta antes del frame', (
    tester,
  ) async {
    var reloads = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            listenForPermissionReload(
              ref,
              _permissionProvider,
              () => reloads++,
            );
            ref.watch(_permissionProvider);
            return const MaterialApp(home: SizedBox());
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SizedBox)),
    );
    container.invalidate(_permissionProvider);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(reloads, 0);
  });
}
