import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/sugeridos/data/sugeridos_api.dart';

void main() {
  test(
    'PDF consulta la entrega por orden sin pedir detalle administrativo',
    () async {
      final calls = <String>[];
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              calls.add(options.path);
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'SUC': 'DF04',
                    'DESC': 'Centro',
                    'DIRECCION': 'Calle',
                    'CONTACTO': 'Tienda',
                  },
                ),
              );
            },
          ),
        );
      final branch = await SugeridosApi(dio).fetchEntrega('OC1');
      expect(calls, ['/sugeridos/OC1/entrega']);
      expect(branch.direccion, 'Calle');
      expect(branch.contacto, 'Tienda');
      expect(branch.suc, 'DF04');
    },
  );
}
