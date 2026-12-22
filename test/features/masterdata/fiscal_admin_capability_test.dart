import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/empresas/entidades_fiscales_page.dart';
import 'package:ioe_app/features/masterdata/empresas/empresas_providers.dart';
import 'package:ioe_app/features/masterdata/users/users_providers.dart';

void main() {
  testWidgets('catálogos fiscales esperan capacidad admin del servidor', (
    tester,
  ) async {
    final pending = Completer<bool>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) => pending.future),
          entidadesFiscalesListProvider.overrideWith((ref) async => const []),
          sucursalesFiscalesProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: EntidadesFiscalesPage()),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Acceso exclusivo de ADMIN.'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('capacidad false niega UI fiscal aun con datos disponibles', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => false),
          entidadesFiscalesListProvider.overrideWith((ref) async => const []),
          sucursalesFiscalesProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: EntidadesFiscalesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acceso exclusivo de ADMIN.'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('capacidad true habilita pantalla fiscal', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          entidadesFiscalesListProvider.overrideWith((ref) async => const []),
          sucursalesFiscalesProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: EntidadesFiscalesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No hay entidades fiscales registradas.'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('error de capacidad fiscal ofrece reintento y niega acciones', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith(
            (ref) async => throw StateError('offline'),
          ),
          entidadesFiscalesListProvider.overrideWith((ref) async => const []),
          sucursalesFiscalesProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: EntidadesFiscalesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reintentar verificación de acceso'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
