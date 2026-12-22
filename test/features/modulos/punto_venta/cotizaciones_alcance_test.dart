import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_api.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_page.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizaciones_providers.dart';

void main() {
  test('solo permite modificar borradores con U', () {
    expect(cotizacionEditable('PENDIENTE', false), isFalse);
    expect(cotizacionEditable('PENDIENTE', true), isTrue);
    expect(cotizacionEditable(' editando ', true), isTrue);
    expect(cotizacionEditable('PAGADO', true), isFalse);
    expect(cotizacionEditable(null, true), isFalse);
  });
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
                    : [],
              ),
            );
          },
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cotizacionesApiProvider.overrideWith((ref) => CotizacionesApi(dio)),
          ],
          child: const MaterialApp(home: CotizacionesPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests.map((r) => r.path), [
        '/pvctrfolasvr/alcance',
        '/pvctrfolasvr',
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
}
