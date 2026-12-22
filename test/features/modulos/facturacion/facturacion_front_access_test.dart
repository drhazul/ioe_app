import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_api.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_facturado_actions.dart';

void main() {
  test(
    'vista de consulta marca lecturas y deja escrituras en FACTURA',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://unit.test'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            final data = options.path.endsWith('/sucursales')
                ? <Map<String, dynamic>>[
                    {'SUC': 'DF04', 'DESC': 'Sucursal de prueba'},
                  ]
                : <String, dynamic>{'data': <dynamic>[]};
            handler.resolve(Response(requestOptions: options, data: data));
          },
        ),
      );

      final viewApi = FacturacionApi(dio, vistaConsulta: true);
      final branches = await viewApi.fetchSucursales();
      expect(branches.single.suc, 'DF04');
      expect(branches.single.desc, 'Sucursal de prueba');
      await viewApi.fetchPendientes(page: 1, pageSize: 10);
      await viewApi.validarIdFolsPendientes(['FOL-1']);
      await viewApi.fetchPendientesByIdFols(['FOL-1']);
      await viewApi.validar('FOL-1');
      await viewApi.obtenerArtefactos('FOL-1');
      await viewApi.previewUnificacion(['FOL-1', 'FOL-2']);
      await viewApi.detalleUnificacion('U-1');
      await viewApi.refrescarEstado('FOL-1');
      await viewApi.reenviarEmail('FOL-1');
      await viewApi.cancelar('FOL-1');

      final lecturaPaths = {
        '/facturacion/sucursales',
        '/facturacion/pendientes',
        '/facturacion/pendientes/validar-idfols',
        '/facturacion/pendientes/idfols',
        '/facturacion/FOL-1/validar',
        '/facturacion/FOL-1/artifacts',
        '/facturacion/unificaciones/preview',
        '/facturacion/unificaciones/U-1',
      };
      final readRequests = requests.where(
        (request) => lecturaPaths.contains(request.path),
      );
      expect(readRequests, hasLength(lecturaPaths.length));
      expect(
        readRequests.every(
          (request) => request.headers['x-ioe-vista'] == 'consulta',
        ),
        isTrue,
      );
      final writeRequests = requests.where(
        (request) => !lecturaPaths.contains(request.path),
      );
      expect(writeRequests, hasLength(3));
      expect(
        writeRequests.every(
          (request) => !request.headers.containsKey('x-ioe-vista'),
        ),
        isTrue,
      );

      final gestionApi = FacturacionApi(dio);
      await gestionApi.fetchSucursales();
      expect(requests.last.headers.containsKey('x-ioe-vista'), isFalse);
    },
  );

  testWidgets('acciones de registros facturados se ocultan sin permiso', (
    tester,
  ) async {
    Widget buildActions(bool canManage) => MaterialApp(
      home: Scaffold(
        body: FacturacionFacturadoActions(
          canManage: canManage,
          selectedIdFol: 'FOL-1',
          onRefresh: () {},
          onResend: () {},
          onCancel: () {},
        ),
      ),
    );

    await tester.pumpWidget(buildActions(false));

    expect(find.text('REFRESCAR ESTADO'), findsNothing);
    expect(find.text('REENVIAR XML/PDF'), findsNothing);
    expect(find.text('CANCELAR'), findsNothing);

    await tester.pumpWidget(buildActions(true));
    expect(find.text('REFRESCAR ESTADO'), findsOneWidget);
    expect(find.text('REENVIAR XML/PDF'), findsOneWidget);
    expect(find.text('CANCELAR'), findsOneWidget);
  });
}
