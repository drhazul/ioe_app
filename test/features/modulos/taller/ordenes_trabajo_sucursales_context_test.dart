import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_api.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_page.dart';

void main() {
  test('orders branch catalog passes caller Front context', () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://unit.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(Response(requestOptions: options, data: const []));
        },
      ),
    );
    final api = OrdenesTrabajoApi(dio);

    await api.fetchSucursales(frontCode: 'DAT_JAO_ORD');
    await api.fetchSucursales(frontCode: 'DAT_JAO_ORDENES_VENCER');
    await api.fetchSucursales(frontCode: 'DAT_JAO_MERMA_AUTORIZADAS');

    expect(requests.map((request) => request.path).toList(), [
      '/dat-suc/consulta/DAT_JAO_ORD',
      '/dat-suc/consulta/DAT_JAO_ORDENES_VENCER',
      '/dat-suc/consulta/DAT_JAO_MERMA_AUTORIZADAS',
    ]);
  });

  test('ORD page chooses Front matching panel and report mode', () {
    expect(
      const OrdenesTrabajoPage().sucursalFrontCode,
      'DAT_JAO_ORD',
    );
    expect(
      const OrdenesTrabajoPage(panelMode: OrdenesTrabajoPanelMode.estado)
          .sucursalFrontCode,
      'DAT_JAO_ORD_ESTADO',
    );
    expect(
      const OrdenesTrabajoPage(panelMode: OrdenesTrabajoPanelMode.entregadas)
          .sucursalFrontCode,
      'DAT_JAO_ORD_ENTREGADAS',
    );
    expect(
      const OrdenesTrabajoPage(isReportesTaller: true).sucursalFrontCode,
      'DAT_JAO_REP',
    );
  });
}
