import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('module selector sends caller Front context; direct endpoint stays separate', () async {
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
    final api = SucursalesApi(dio, Storage());

    await api.fetchSucursalesForFront('DAT_JAA_CAT');
    await api.fetchSucursales();

    expect(requests.map((request) => request.path).toList(), [
      '/dat-suc/consulta/DAT_JAA_CAT',
      '/dat-suc',
    ]);
  });

  test('empty caller Front is rejected locally', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://unit.test'));
    final api = SucursalesApi(dio, Storage());

    await expectLater(api.fetchSucursalesForFront('  '), throwsArgumentError);
  });
}
