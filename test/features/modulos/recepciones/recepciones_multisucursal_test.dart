import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';
import 'package:ioe_app/core/auth/auth_state.dart';
import 'package:ioe_app/core/storage.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/modulos/recepciones/data/recepciones_api.dart';
import 'package:ioe_app/features/modulos/recepciones/presentation/pages/recepciones_page.dart';
import 'package:ioe_app/features/modulos/recepciones/providers/recepciones_provider.dart';

void main() {
  testWidgets(
    'encargado multisucursal filtra catálogo autorizado sin sucursal fija ni pestañas administrativas',
    (tester) async {
      final requests = <({String path, Map<String, dynamic> query})>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add((
              path: options.path,
              query: Map<String, dynamic>.from(options.queryParameters),
            ));
            final dynamic data = switch (options.path) {
              '/recepciones/catalogos/proveedores' => <dynamic>[],
              '/recepciones/catalogos/sucursales' => [
                {'SUC': 'DF01', 'NOMBRE': 'Sucursal 01'},
                {'SUC': 'DF02', 'NOMBRE': 'Sucursal 02'},
              ],
              '/recepciones' => {
                'items': <dynamic>[],
                'total': 0,
                'page': 1,
                'limit': 30,
              },
              _ => <String, dynamic>{},
            };
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                data: data,
                statusCode: 200,
              ),
            );
          },
        ),
      );

      final container = ProviderContainer(
        overrides: [
          storageProvider.overrideWith((ref) => _EmptyStorage()),
          authControllerProvider.overrideWith((ref) {
            final controller = AuthController(ref);
            controller.state = const AuthState(
              isLoading: false,
              isAuthenticated: true,
              userId: 13008,
              username: 'encargado',
              suc: 'DF01',
              roleId: 13008,
              mustChangePassword: false,
            );
            return controller;
          }),
          recepcionesApiProvider.overrideWith((ref) => RecepcionesApi(dio)),
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            expect(query, recepcionesCrudQuery);
            return const EffectiveFrontCrudPermission(canRead: true);
          }),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: RecepcionesPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pedidos pendientes'), findsOneWidget);
      expect(find.text('Histórico'), findsNothing);
      expect(find.text('Indicadores'), findsNothing);

      final sucursalFilter = find.byType(DropdownButtonFormField<String>);
      expect(sucursalFilter, findsOneWidget);
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(sucursalFilter)
            .initialValue,
        isNull,
      );

      await tester.tap(find.text('Filtrar'));
      await tester.pumpAndSettle();
      final allBranchesRequest = requests.lastWhere(
        (request) => request.path == '/recepciones',
      );
      expect(allBranchesRequest.query.containsKey('suc'), isFalse);

      await tester.tap(sucursalFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DF02').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filtrar'));
      await tester.pumpAndSettle();

      final selectedBranchRequest = requests.lastWhere(
        (request) => request.path == '/recepciones',
      );
      expect(selectedBranchRequest.query['suc'], 'DF02');

      await tester.tap(find.text('Limpiar filtros'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(sucursalFilter)
            .initialValue,
        isNull,
      );
    },
  );
}

class _EmptyStorage extends Storage {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<DateTime?> getLastActivityAt() async => null;

  @override
  Future<String?> getRefreshToken() async => null;
}
