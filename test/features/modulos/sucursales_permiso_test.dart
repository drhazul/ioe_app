import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/sugeridos/data/sugeridos_api.dart';
import 'package:ioe_app/features/modulos/sugeridos/providers/sugeridos_provider.dart';
import 'package:ioe_app/features/modulos/transferencias/data/transferencia_api.dart';
import 'package:ioe_app/features/modulos/transferencias/providers/transferencia_provider.dart';

void main() {
  test(
    'catálogos rechazan sin R y descartan respuesta tras revocación',
    () async {
      var allowed = false;
      final pending = <Completer<Response<dynamic>>>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final response = Completer<Response<dynamic>>();
              pending.add(response);
              response.future.then(handler.resolve);
            },
          ),
        );
      final container = ProviderContainer(
        overrides: [
          effectiveFrontCrudPermissionProvider.overrideWith(
            (ref, query) async =>
                EffectiveFrontCrudPermission(canRead: allowed),
          ),
          sugeridosApiProvider.overrideWithValue(SugeridosApi(dio)),
          transferenciaApiProvider.overrideWithValue(TransferenciaApi(dio)),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(() => dio.close(force: true));
      final providers = [
        ordenesSucursalesProvider,
        sugeridosSucursalesProvider,
        transferenciaSucursalesProvider,
        transferenciaReportesSucursalesProvider,
        transferenciaOrigenesProvider('DF01'),
      ];
      final subs = [
        for (final provider in providers) container.listen(provider, (_, _) {}),
      ];
      addTearDown(() {
        for (final sub in subs) {
          sub.close();
        }
      });
      for (final provider in providers) {
        await expectLater(container.read(provider.future), throwsStateError);
      }
      expect(pending, isEmpty);
      allowed = true;
      for (final query in [
        ordenesCompraCrudQuery,
        sugeridosCalculoCrudQuery,
        transferenciaCrudQuery,
        transferenciaReportCrudQuery,
      ]) {
        container.invalidate(effectiveFrontCrudPermissionProvider(query));
      }
      await Future<void>.delayed(Duration.zero);
      for (final query in [
        ordenesCompraCrudQuery,
        sugeridosCalculoCrudQuery,
        transferenciaCrudQuery,
        transferenciaReportCrudQuery,
      ]) {
        await container.read(
          effectiveFrontCrudPermissionProvider(query).future,
        );
      }
      for (final provider in providers) {
        container.read(provider.future).ignore();
      }
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pending, hasLength(5));
      allowed = false;
      for (final query in [
        ordenesCompraCrudQuery,
        sugeridosCalculoCrudQuery,
        transferenciaCrudQuery,
        transferenciaReportCrudQuery,
      ]) {
        container.invalidate(effectiveFrontCrudPermissionProvider(query));
      }
      await Future<void>.delayed(Duration.zero);
      for (final provider in providers) {
        container.read(provider.future).ignore();
      }
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      for (final response in pending) {
        response.complete(
          Response(
            requestOptions: RequestOptions(path: '/test'),
            data: ['DF01'],
            statusCode: 200,
          ),
        );
      }
      await Future<void>.delayed(Duration.zero);
      for (final provider in providers) {
        await expectLater(container.read(provider.future), throwsStateError);
        expect(container.read(provider).asData, isNull);
      }
      expect(pending, hasLength(5));
    },
  );
}
