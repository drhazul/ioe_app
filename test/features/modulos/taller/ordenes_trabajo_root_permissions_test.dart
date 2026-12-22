import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_page.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_providers.dart';

void main() {
  test('anulados con R solicita panel con contexto correcto', () async {
    final adapter = _SuccessAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://ordenes.test'))
      ..httpClientAdapter = adapter;
    final container = ProviderContainer(overrides: [
      dioProvider.overrideWithValue(dio),
      effectiveFrontCrudPermissionProvider(ordenesTrabajoCrudQuery)
          .overrideWith((ref) async => const EffectiveFrontCrudPermission(canRead: true)),
    ]);
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));
    final panel = await container.read(ordenesTrabajoPanelProvider(OrdenesTrabajoPanelMode.anulados).future);
    expect(panel.panelMode, OrdenesTrabajoPanelMode.anulados);
    expect(panel.allowedSucs, ['DF01']);
    expect(panel.items, isEmpty);
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.path, '/ordenes-trabajo');
    expect(adapter.requests.single.queryParameters['panelMode'], 'anulados');
  });
  test('el provider raíz no consulta API sin R', () async {
    final adapter = _NoRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://ordenes.test'))
      ..httpClientAdapter = adapter;
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        effectiveFrontCrudPermissionProvider(
          ordenesTrabajoCrudQuery,
        ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));

    await expectLater(
      container.read(
        ordenesTrabajoPanelProvider(OrdenesTrabajoPanelMode.operativo).future,
      ),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, isEmpty);
    await expectLater(
      container.read(ordenesTrabajoPanelProvider(OrdenesTrabajoPanelMode.anulados).future),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, isEmpty);
  });

  testWidgets('la ruta directa del panel muestra denegación sin R', (
    tester,
  ) async {
    final adapter = _NoRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://ordenes.test'))
      ..httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          storageProvider.overrideWithValue(_JwtStorage()),
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoCrudQuery,
          ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
        ],
        child: const MaterialApp(home: OrdenesTrabajoPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para Órdenes de Trabajo.'),
      findsOneWidget,
    );
    expect(adapter.requests, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    dio.close(force: true);
  });
}

class _JwtStorage extends Storage {
  @override
  Future<String?> getAccessToken() async => 'header.e30.signature';
}

class _NoRequestsAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    throw StateError('Unexpected request');
  }

  @override
  void close({bool force = false}) {}
}

class _SuccessAdapter extends _NoRequestsAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return ResponseBody.fromString('{"panelMode":"anulados","allowedSucs":["DF01"],"items":[],"total":0}', 200, headers: {Headers.contentTypeHeader: ['application/json']});
  }
}
