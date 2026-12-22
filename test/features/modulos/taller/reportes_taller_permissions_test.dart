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
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_providers.dart';

void main() {
  testWidgets('without R denies direct route before loading report data', (
    tester,
  ) async {
    final adapter = _NoReportRequestsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://reportes-taller.test'))
      ..httpClientAdapter = adapter;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          storageProvider.overrideWithValue(_NoTokenStorage()),
          effectiveFrontCrudPermissionProvider(
            ordenesTrabajoReportCrudQuery,
          ).overrideWith(
            (ref) async => const EffectiveFrontCrudPermission(
              canCreate: true,
              canUpdate: true,
              canDelete: true,
            ),
          ),
        ],
        child: const MaterialApp(
          home: OrdenesTrabajoPage(isReportesTaller: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No tienes permiso de lectura para Reportes de Taller.'),
      findsOneWidget,
    );
    expect(find.text('Opciones de Trabajo'), findsNothing);
    expect(adapter.requests, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    dio.close(force: true);
  });
}

class _NoTokenStorage extends Storage {
  @override
  Future<String?> getAccessToken() async => null;
}

class _NoReportRequestsAdapter implements HttpClientAdapter {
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
