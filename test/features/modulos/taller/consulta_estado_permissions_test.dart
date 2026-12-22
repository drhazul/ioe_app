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
  testWidgets('without R denies direct Estado route before panel requests', (
    tester,
  ) async {
    final adapter = _NoEstadoRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://consulta-estado.test'))
      ..httpClientAdapter = adapter;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          storageProvider.overrideWithValue(_JwtStorage()),
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoEstadoCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canCreate: true,
              canUpdate: true,
              canDelete: true,
            ),
          ),
        ],
        child: const MaterialApp(
          home: OrdenesTrabajoPage(panelMode: OrdenesTrabajoPanelMode.estado),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No tienes permiso de lectura para Consulta Estado de Órdenes.',
      ),
      findsOneWidget,
    );
    expect(find.text('Opciones de Trabajo'), findsNothing);
    expect(adapter.requests, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    dio.close(force: true);
  });

  test('panel provider refuses to load when Estado lacks R', () async {
    final adapter = _NoEstadoRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://consulta-estado.test'))
      ..httpClientAdapter = adapter;
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        effectiveFrontCrudPermissionProvider(
          ordenesTrabajoEstadoCrudQuery,
        ).overrideWith((ref) async => const EffectiveFrontCrudPermission()),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => dio.close(force: true));

    await expectLater(
      container.read(
        ordenesTrabajoPanelProvider(OrdenesTrabajoPanelMode.estado).future,
      ),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, isEmpty);
  });
}

class _JwtStorage extends Storage {
  @override
  Future<String?> getAccessToken() async => 'header.e30.signature';
}

class _NoEstadoRequestsAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    throw StateError('Unexpected request: ${options.method} ${options.path}');
  }

  @override
  void close({bool force = false}) {}
}
