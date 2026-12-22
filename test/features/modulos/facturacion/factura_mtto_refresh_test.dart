import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/facturacion/facturacion_mtto_cliente_providers.dart';

void main() {
  for (final vista in ['mtto', 'credito']) {
    test(
      'refresca alcance y deniega clientes para $vista al revocar R',
      () async {
        var allowed = true;
        final requests = <RequestOptions>[];
        final dio = Dio(BaseOptions(baseUrl: 'http://test.local'));
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requests.add(options);
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: options.path.endsWith('sucursales-autorizadas')
                      ? ['DF01']
                      : [],
                ),
              );
            },
          ),
        );
        final container = ProviderContainer(
          overrides: [
            dioProvider.overrideWithValue(dio),
            effectiveFrontCrudPermissionProvider.overrideWith(
              (ref, query) async =>
                  EffectiveFrontCrudPermission(canRead: allowed),
            ),
          ],
        );
        addTearDown(container.dispose);
        final branchProvider = facturaMttoAllowedSucursalesProvider(vista);
        final clientProvider = facturaClientesProvider(
          FacturaClientesFilter(vista: vista),
        );
        final branchListener = container.listen(branchProvider, (_, _) {});
        final clientListener = container.listen(clientProvider, (_, _) {});
        addTearDown(branchListener.close);
        addTearDown(clientListener.close);
        await container.read(branchProvider.future);
        await container.read(clientProvider.future);
        expect(requests.length, 2);
        allowed = false;
        container.invalidate(
          effectiveFrontCrudPermissionProvider(
            facturaClientesPermissionQuery(vista),
          ),
        );
        await expectLater(
          container.read(branchProvider.future),
          throwsStateError,
        );
        await expectLater(
          container.read(clientProvider.future),
          throwsStateError,
        );
        expect(requests.length, 2);
      },
    );
  }
}
