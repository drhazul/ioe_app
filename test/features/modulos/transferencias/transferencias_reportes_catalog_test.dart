import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/modulos/transferencias/presentation/pages/transferencias_reportes_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/transferencias/data/transferencia_api.dart';
import 'package:ioe_app/features/modulos/transferencias/providers/transferencia_provider.dart';

void main() {
  for (final denied in [true, false]) {
    testWidgets('reportes respeta autorización API con 403=$denied', (tester) async {
      await tester.pumpWidget(ProviderScope(overrides: [
        transferenciaReportCrudPermissionProvider.overrideWith((ref) async =>
            const EffectiveFrontCrudPermission(canRead: true)),
        transferenciaReportesSucursalesProvider.overrideWith((ref) async {
          if (denied) {
            final request = RequestOptions(path: '/transferencias/catalogos/sucursales');
            throw DioException(requestOptions: request,
                response: Response(requestOptions: request, statusCode: 403));
          }
          return ['DF01'];
        }),
      ], child: const MaterialApp(home: TransferenciasReportesPage())));
      await tester.pumpAndSettle();
      expect(find.text('Filtrar'), denied ? findsNothing : findsOneWidget);
      expect(find.textContaining('Sin autorización'), denied ? findsOneWidget : findsNothing);
    });
  }
  test(
    'catálogo de reportes usa permiso separado del catálogo operativo',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://unit.test'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(
              Response(
                requestOptions: options,
                data: ['DF04'],
                statusCode: 200,
              ),
            );
          },
        ),
      );
      final permissions = <String>[];
      final container = ProviderContainer(
        overrides: [
          transferenciaCrudPermissionProvider.overrideWith((ref) async {
            permissions.add('operativo');
            return const EffectiveFrontCrudPermission(canRead: true);
          }),
          transferenciaReportCrudPermissionProvider.overrideWith((ref) async {
            permissions.add('reportes');
            return const EffectiveFrontCrudPermission(canRead: true);
          }),
          transferenciaApiProvider.overrideWith((ref) => TransferenciaApi(dio)),
        ],
      );
      addTearDown(container.dispose);

      expect(
        await container.read(transferenciaReportesSucursalesProvider.future),
        ['DF04'],
      );
      expect(requests.single.path, '/transferencias/catalogos/sucursales');
      expect(requests.single.queryParameters, {'reportes': 1});
      expect(permissions, ['reportes']);

      requests.clear();
      await container.read(transferenciaSucursalesProvider.future);
      expect(permissions, ['reportes', 'operativo']);
      expect(requests.single.queryParameters, isEmpty);
    },
  );
}
