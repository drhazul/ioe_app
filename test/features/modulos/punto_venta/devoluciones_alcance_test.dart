import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/devoluciones/devoluciones_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/devoluciones/devoluciones_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/devoluciones/devoluciones_providers.dart';
import 'package:ioe_app/features/modulos/punto_venta/devoluciones/detalle/detalle_devolucion_resumen_page.dart';

void main() {
  for (final create in [false, true]) {
    testWidgets('Panel usa asignaciones y OPV propio con alta $create', (
      tester,
    ) async {
      final requests = <RequestOptions>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(
              Response(
                requestOptions: options,
                data: options.path.endsWith('/alcance')
                    ? {
                        'accesoTotal': false,
                        'sucursales': ['DF02', 'DF03'],
                        'suc': 'DF02',
                        'opv': 'ADMIN',
                        'canCreate': create,
                        'canUpdate': false,
                      }
                    : {'items': []},
              ),
            );
          },
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            devolucionesApiProvider.overrideWith((ref) => DevolucionesApi(dio)),
          ],
          child: const MaterialApp(home: DevolucionesPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests.map((r) => r.path), [
        '/pv/devoluciones/alcance',
        '/pv/devoluciones',
      ]);
      expect(requests.last.queryParameters, {'suc': 'DF02', 'opv': 'ADMIN'});
      expect(
        tester
                .widget<FloatingActionButton>(find.byType(FloatingActionButton))
                .onPressed !=
            null,
        create,
      );
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    });
  }
  testWidgets('Sin U no prepara devolución por ruta directa', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devolucionesPuedeActualizarProvider.overrideWith(
            (ref) async => false,
          ),
          devolucionDetallePreparadoProvider.overrideWith((ref, id) async {
            fail('No debe preparar el ticket');
          }),
        ],
        child: const MaterialApp(
          home: DetalleDevolucionResumenPage(idfolDev: 'F1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Preparar requiere'), findsOneWidget);
  });
}
