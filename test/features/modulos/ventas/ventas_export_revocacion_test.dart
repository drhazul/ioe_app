import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_api.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_models.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_page.dart';
import 'package:ioe_app/features/modulos/ventas/ventas_providers.dart';

class TestPicker extends FilePicker {
  int saves = 0;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    saves++;
    return null;
  }
}

class DeferredApi extends VentasApi {
  DeferredApi() : super(Dio());
  final pending = Completer<Uint8List>();
  int requests = 0;
  @override
  Future<Uint8List> exportExcel({
    required String tipo,
    required VentasFiltros filtros,
    void Function(int, int)? onReceiveProgress,
  }) {
    requests++;
    return pending.future;
  }

  @override
  Future<Uint8List> exportPdf({
    required String tipo,
    required VentasFiltros filtros,
    void Function(int, int)? onReceiveProgress,
  }) {
    requests++;
    return pending.future;
  }
}

final readAllowed = StateProvider<bool>((ref) => true);

void main() {
  for (final scenario in ['permitida', 'revocada', 'pantalla cerrada']) {
    testWidgets('exportación diferida $scenario', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final picker = TestPicker();
      FilePicker.platform = picker;
      final api = DeferredApi();
      final container = ProviderContainer(
        overrides: [
          ventasApiProvider.overrideWithValue(api),
          ventasCrudPermissionProvider.overrideWith(
            (ref) async =>
                EffectiveFrontCrudPermission(canRead: ref.watch(readAllowed)),
          ),
          ventasResumenProvider.overrideWith(
            (ref, filtros) async => VentasResumen.fromJson({}),
          ),
          ventasSucursalesProvider.overrideWith((ref) async => []),
        ],
      );
      addTearDown(container.dispose);
      // El router mantiene el permiso observado. Aquí probamos la página
      // aún montada para comprobar la segunda validación antes de guardar.
      final listener = container.listen(
        ventasCrudPermissionProvider,
        (_, _) {},
      );
      addTearDown(listener.close);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: VentasPage()),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Exportar Excel');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(api.requests, 1);
      if (scenario == 'pantalla cerrada') {
        await tester.pumpWidget(const SizedBox.shrink());
      } else if (scenario == 'revocada') {
        container.read(readAllowed.notifier).state = false;
        await tester.pump();
        expect(
          (await container.read(ventasCrudPermissionProvider.future)).canRead,
          isFalse,
        );
      }
      api.pending.complete(Uint8List.fromList([1, 2, 3]));
      await tester.pumpAndSettle();
      expect(picker.saves, scenario == 'permitida' ? 1 : 0);
      expect(tester.takeException(), isNull);
    });
  }
  for (final scenario in ['permitida', 'revocada', 'pantalla cerrada']) {
    testWidgets('exportación PDF diferida $scenario', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const channel = MethodChannel('net.nfet.printing');
      var shares = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'sharePdf') shares++;
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final api = DeferredApi();
      final container = ProviderContainer(
        overrides: [
          ventasApiProvider.overrideWithValue(api),
          ventasCrudPermissionProvider.overrideWith(
            (ref) async =>
                EffectiveFrontCrudPermission(canRead: ref.watch(readAllowed)),
          ),
          ventasResumenProvider.overrideWith(
            (ref, filtros) async => VentasResumen.fromJson({}),
          ),
          ventasSucursalesProvider.overrideWith((ref) async => []),
        ],
      );
      addTearDown(container.dispose);
      final listener = container.listen(
        ventasCrudPermissionProvider,
        (_, _) {},
      );
      addTearDown(listener.close);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: VentasPage()),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Exportar PDF');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(api.requests, 1);
      if (scenario == 'pantalla cerrada') {
        await tester.pumpWidget(const SizedBox.shrink());
      } else if (scenario == 'revocada') {
        container.read(readAllowed.notifier).state = false;
        await tester.pump();
        expect(
          (await container.read(ventasCrudPermissionProvider.future)).canRead,
          isFalse,
        );
      }
      api.pending.complete(Uint8List.fromList([1, 2, 3]));
      await tester.pumpAndSettle();
      expect(shares, scenario == 'permitida' ? 1 : 0);
      expect(tester.takeException(), isNull);
    });
  }
}
