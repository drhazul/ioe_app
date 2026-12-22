import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/cfdi_quadrum_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/facturacion_quadrum_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/Pruebas_api/quadrum_folio_acciones.dart';
import 'package:ioe_app/features/modulos/facturacion/csd/csd_providers.dart';

final permissionState = StateProvider<bool>((ref) => true);

void main() {
  testWidgets('revocar U durante confirmación no envía cancelación', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var calls = 0;
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost'))
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            calls++;
            handler.resolve(Response(requestOptions: options, data: {}));
          },
        ),
      );
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(dio),
        cfdiQuadrumCrudPermissionProvider.overrideWith(
          (ref) async => EffectiveFrontCrudPermission(
            canRead: true,
            canUpdate: ref.watch(permissionState),
          ),
        ),
        csdEstadosPorFolioProvider.overrideWith((ref, _) async => const {}),
        cfdiEstadoProvider.overrideWith(
          (ref) async => {
            'pac': {'ambiente': 'PRODUCCION'},
          },
        ),
        cfdiMotivosCancelacionProvider.overrideWith((ref) async => []),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => mostrarAccionesQuadrum(context, {
                  'IDFOL': 'F',
                  'CFDI_UUID': '123',
                  'CFDI_PAC': 'QUADRUM',
                  'IMPT': 100,
                }),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar CFDI'));
    await tester.pumpAndSettle();
    container.read(permissionState.notifier).state = false;
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Confirmar').last);
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
}
