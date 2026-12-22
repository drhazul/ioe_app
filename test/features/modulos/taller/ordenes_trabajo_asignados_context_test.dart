import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_api.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';

void main() {
  test('cada panel resuelve contexto Front cerrado para el catálogo', () {
    expect(
      OrdenesTrabajoColaboradoresContext.fromPanelMode(
        OrdenesTrabajoPanelMode.operativo,
      ),
      OrdenesTrabajoColaboradoresContext.operativo,
    );
    expect(
      OrdenesTrabajoColaboradoresContext.fromPanelMode(
        OrdenesTrabajoPanelMode.operativo,
        reportesTaller: true,
      ),
      OrdenesTrabajoColaboradoresContext.reportes,
    );
    expect(
      OrdenesTrabajoColaboradoresContext.fromPanelMode(
        OrdenesTrabajoPanelMode.estado,
      ),
      OrdenesTrabajoColaboradoresContext.estado,
    );
    expect(
      OrdenesTrabajoColaboradoresContext.fromPanelMode(
        OrdenesTrabajoPanelMode.anulados,
      ),
      OrdenesTrabajoColaboradoresContext.anulados,
    );
    expect(
      OrdenesTrabajoColaboradoresContext.fromPanelMode(
        OrdenesTrabajoPanelMode.entregadas,
      ),
      OrdenesTrabajoColaboradoresContext.entregadas,
    );
  });

  test(
    'el API envía contexto allowlisted y sucursal al lookup genérico',
    () async {
      final adapter = _RecordingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://ordenes.test'))
        ..httpClientAdapter = adapter;
      final api = OrdenesTrabajoApi(dio);

      for (final context in OrdenesTrabajoColaboradoresContext.values) {
        await api.fetchAsignarColaboradores('DF04', context: context);
        final request = adapter.requests.last;
        expect(request.path, '/ordenes-trabajo/asignar/colaboradores');
        expect(request.queryParameters['suc'], 'DF04');
        expect(request.queryParameters['context'], context.apiValue);
      }

      dio.close(force: true);
    },
  );

  test(
    'la asignación operativa conserva su ruta y no envía contexto libre',
    () async {
      final adapter = _RecordingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://ordenes.test'))
        ..httpClientAdapter = adapter;
      final api = OrdenesTrabajoApi(dio);

      await api.fetchAsignarColaboradores(
        'DF04',
        paraAsignacion: true,
        context: OrdenesTrabajoColaboradoresContext.vencer,
      );

      final request = adapter.requests.single;
      expect(request.path, '/ordenes-trabajo/asignar/colaboradores-operacion');
      expect(request.queryParameters['suc'], 'DF04');
      expect(request.queryParameters.containsKey('context'), isFalse);
      dio.close(force: true);
    },
  );
}

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(const {'items': <Object>[]}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
