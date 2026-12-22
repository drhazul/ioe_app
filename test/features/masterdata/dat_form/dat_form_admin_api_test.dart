import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/dat_form/dat_form_api.dart';

void main() {
  test('administración usa rutas CRUD dedicadas', () async {
    final calls = <String>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            calls.add('${options.method} ${options.path}');
            final item = {'idform': 42, 'form': 'TEST', 'estado': true};
            handler.resolve(
              Response(
                requestOptions: options,
                data:
                    options.method == 'GET' && options.path == '/dat-form/admin'
                    ? [item]
                    : item,
              ),
            );
          },
        ),
      );
    final api = DatFormApi(dio);
    expect((await api.fetchAdminDatForms()).single.idform, 42);
    await api.fetchAdminDatForm(42);
    await api.createAdminDatForm({'FORM': 'TEST'});
    await api.updateAdminDatForm(42, {'NOM': 'Prueba'});
    await api.updateAdminDatFormEstado(42, true);
    await api.deleteAdminDatForm(42);
    expect(calls, [
      'GET /dat-form/admin',
      'GET /dat-form/admin/42',
      'POST /dat-form/admin',
      'PATCH /dat-form/admin/42',
      'PATCH /dat-form/admin/42/estado',
      'DELETE /dat-form/admin/42',
    ]);
  });
}
