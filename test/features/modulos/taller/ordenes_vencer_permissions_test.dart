import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_providers.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_vencer_page.dart';

void main() {
  testWidgets('without R denies the page before catalog or list requests', (
    tester,
  ) async {
    final adapter = _NoReadAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://ordenes-vencer.test'))
      ..httpClientAdapter = adapter;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoVencerCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canCreate: true,
              canUpdate: true,
            ),
          ),
        ],
        child: const MaterialApp(home: OrdenesVencerPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para Órdenes a Vencer.'),
      findsOneWidget,
    );
    expect(adapter.requests, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    dio.close(force: true);
  });
}

class _NoReadAdapter implements HttpClientAdapter {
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
