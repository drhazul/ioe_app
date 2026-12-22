import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_page.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_providers.dart';

void main() {
  testWidgets('sin R bloquea acceso directo a entregadas antes del panel', (tester) async {
    final adapter = _NoRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://entregadas.test'))..httpClientAdapter = adapter;
    await tester.pumpWidget(ProviderScope(overrides: [
      dioProvider.overrideWithValue(dio), storageProvider.overrideWithValue(_JwtStorage()),
      effectiveFrontCrudPermissionProvider(ordenesTrabajoEntregadasCrudQuery).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
    ], child: const MaterialApp(home: OrdenesTrabajoPage(panelMode: OrdenesTrabajoPanelMode.entregadas))));
    await tester.pumpAndSettle();
    expect(find.text('No tienes permiso de lectura para Órdenes Entregadas.'), findsOneWidget);
    expect(adapter.requests, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    dio.close(force: true);
  });
  test('provider de entregadas no consulta API sin R', () async {
    final adapter = _NoRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://entregadas.test'))..httpClientAdapter = adapter;
    final container = ProviderContainer(overrides: [
      dioProvider.overrideWithValue(dio),
      effectiveFrontCrudPermissionProvider(ordenesTrabajoEntregadasCrudQuery).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
    ]);
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));
    await expectLater(container.read(ordenesTrabajoPanelProvider(OrdenesTrabajoPanelMode.entregadas).future), throwsA(isA<StateError>()));
    expect(adapter.requests, isEmpty);
  });
}
class _JwtStorage extends Storage {
  @override
  Future<String?> getAccessToken() async => 'header.e30.signature';
}
class _NoRequestsAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    throw StateError('Unexpected request');
  }
  @override
  void close({bool force = false}) {}
}
