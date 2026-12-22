import 'package:ioe_app/features/masterdata/users/users_providers.dart';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/masterdata/access/access_api.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/access/grupos_front_page.dart';

void main() {
  testWidgets('consulta sin ADMIN no permite modificar CRUD', (tester) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 9,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2028, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => false),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Grupo', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 9,
                codigo: 'DAT_JAO_ORD',
                nombre: 'Órdenes',
                depto: null,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Crear (C)'))
          .onSelected,
      isNull,
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('advierte que órdenes requiere lectura sin cambiar escritura', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 9,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2028, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Grupo', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 9,
                codigo: 'DAT_JAO_ORD',
                nombre: 'Órdenes',
                depto: null,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Crear (C)'));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Órdenes de trabajo requiere lectura (R) para usar sus operaciones; las banderas de escritura por sí solas no habilitan el panel.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Crear (C)'))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Leer (R)'))
          .selected,
      isFalse,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Leer (R)'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Órdenes de trabajo requiere lectura (R) para usar sus operaciones; las banderas de escritura por sí solas no habilitan el panel.',
      ),
      findsNothing,
    );
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Crear (C)'))
          .selected,
      isTrue,
    );
  });

  for (final entry in const {
    '': 'Este Front todavía no tiene Backend en el mapa oficial',
    'INSUMOS_PENDIENTES': 'La integración de Insumos está pendiente',
    'SIN_RUTA_FRONT': 'Este código no abre una pantalla desde Inicio',
    'MENU_FACTURACION': 'Este acceso abre Facturación',
    'MENU_DATOS_MAESTROS': 'Datos Maestros agrupa varias pantallas',
    'ALIAS_PROMOCIONES': 'Configura los permisos en PV_PROMO_GES',
  }.entries) {
    testWidgets('explica ${entry.key} y mantiene CRUD bloqueado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1500, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'data': [
                      {
                        'idModFront': 8,
                        'activo': true,
                        'candidatos': [],
                        if (entry.key.isNotEmpty) 'motivoSinMapa': entry.key,
                      },
                    ],
                  },
                ),
              );
            },
          ),
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            usersAdminCapabilityProvider.overrideWith((ref) async => true),
            accessApiProvider.overrideWith((ref) => AccessApi(dio)),
            frontGruposProvider.overrideWith(
              (ref) async => [
                const AccessGrupoFront(id: 12, nombre: 'Grupo', activo: true),
              ],
            ),
            frontGroupModulesProvider.overrideWith(
              (ref, id) async => [
                const FrontModuloRef(
                  id: 8,
                  codigo: 'DAT_JAO_INSUMO',
                  nombre: 'Insumos',
                  depto: null,
                ),
              ],
            ),
            frontCrudPermissionsProvider.overrideWith(
              (ref, id) async => <FrontCrudPermission>[],
            ),
          ],
          child: const MaterialApp(home: GruposFrontPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Configurar permisos CRUD'));
      await tester.pumpAndSettle();
      expect(find.textContaining(entry.value), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Leer (R)'), findsNothing);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Guardar'),
            )
            .onPressed,
        isNull,
      );
    });
  }

  testWidgets('deja restaurar el máximo activo antes de guardar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const readCreate = FrontCrudPermission(
      idModFront: 8,
      codigoFront: 'VENTAS',
      nombreFront: 'Ventas',
      idModulo: 2006,
      codigoBackend: 'ventas',
      nombreBackend: 'Ventas',
      canRead: true,
      canCreate: true,
      activo: true,
    );
    const readUpdate = FrontCrudPermission(
      idModFront: 8,
      codigoFront: 'VENTAS',
      nombreFront: 'Ventas',
      idModulo: 2007,
      codigoBackend: 'ventas-detalle',
      nombreBackend: 'Detalle ventas',
      canRead: true,
      canUpdate: true,
      activo: true,
    );
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 8,
                      'activo': true,
                      'candidatos': [
                        {
                          'codigo': 'ventas',
                          'idModulo': 2006,
                          'activo': true,
                          'ambiguo': false,
                        },
                        {
                          'codigo': 'ventas-detalle',
                          'idModulo': 2007,
                          'activo': true,
                          'ambiguo': false,
                        },
                      ],
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Grupo', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: null,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => [readCreate, readUpdate],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Actualizar (U)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Conserva el máximo activo (R, C, U)'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilterChip, 'Actualizar (U)'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Actualizar (U)'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('describe controles adicionales para acciones de taller', (
    tester,
  ) async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 9,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2028, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Grupo', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 9,
                codigo: 'DAT_JAO_ORD_ENVIAR',
                nombre: 'Enviar',
                depto: null,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Las acciones de Taller verifican permisos y sucursales; algunas también dependen del rol y estado de la orden.',
      ),
      findsOneWidget,
    );
  });
  testWidgets('no descarta cambios al intentar cambiar de módulo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'data': [
                  {
                    'idModFront': 8,
                    'activo': true,
                    'candidatos': [
                      {'idModulo': 1, 'activo': true, 'ambiguo': false},
                    ],
                  },
                  {
                    'idModFront': 9,
                    'activo': true,
                    'candidatos': [
                      {'idModulo': 2, 'activo': true, 'ambiguo': false},
                    ],
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Grupo', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: null,
              ),
              const FrontModuloRef(
                id: 9,
                codigo: 'CAJA',
                nombre: 'Caja',
                depto: null,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Crear (C)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CAJA · Caja').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Guarda o cancela los cambios antes de cambiar de módulo.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Crear (C)'))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<DropdownButtonFormField<int>>(
            find.byType(DropdownButtonFormField<int>),
          )
          .initialValue,
      8,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('impide cerrar o cambiar permisos mientras guarda', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<void>();
    var permissionLoads = 0;
    const query = EffectiveFrontCrudQuery(
      frontCode: 'VENTAS',
      backendCode: 'MOD_VENTAS',
    );
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.method == 'GET') {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 8,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2006, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          } else {
            await pending.future;
            handler.resolve(Response(requestOptions: options, data: {}));
          }
        },
      ),
    );
    final container = ProviderContainer(
      overrides: [
        effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
          permissionLoads++;
          return EffectiveFrontCrudPermission(canRead: permissionLoads > 1);
        }),
        usersAdminCapabilityProvider.overrideWith((ref) async => true),
        accessApiProvider.overrideWith((ref) => AccessApi(dio)),
        frontGruposProvider.overrideWith(
          (ref) async => [
            const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
          ],
        ),
        frontGroupModulesProvider.overrideWith(
          (ref, id) async => [
            const FrontModuloRef(
              id: 8,
              codigo: 'VENTAS',
              nombre: 'Ventas',
              depto: 'PV',
            ),
          ],
        ),
        frontCrudPermissionsProvider.overrideWith(
          (ref, id) async => <FrontCrudPermission>[],
        ),
      ],
    );
    addTearDown(container.dispose);
    final listener = container.listen(
      effectiveFrontCrudPermissionProvider(query),
      (_, next) {},
    );
    addTearDown(listener.close);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pump();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Crear (C)'))
          .onSelected,
      isNull,
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SizedBox()),
      ),
    );
    pending.complete();
    await tester.pumpAndSettle();
    expect(permissionLoads, greaterThan(1));
    expect(listener.read().asData?.value.canRead, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
    'PUT por Front envía banderas y snapshot sin seleccionar Backend',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(Response(requestOptions: options, data: {}));
          },
        ),
      );
      const permission = FrontCrudPermission(
        idModFront: 8,
        codigoFront: 'VENTAS',
        nombreFront: 'Ventas',
        idModulo: 2006,
        codigoBackend: 'MOD_VENTAS',
        nombreBackend: 'Ventas',
        canRead: true,
        canCreate: true,
        activo: true,
      );
      await AccessApi(
        dio,
      ).setSingleFrontCrudPermissions(12, 8, permission, [permission]);
      expect(
        requests.single.path,
        '/access/grupos-front/12/permisos-crud-front',
      );
      expect(requests.single.data, {
        'idModFront': 8,
        'canRead': true,
        'canCreate': true,
        'canUpdate': false,
        'canDelete': false,
        'activo': true,
        'preserveInactiveMaximum': false,
        'expectedPermisos': [permission.toApiJson()],
      });
    },
  );
  test('GET maps CRUD contract and new pair defaults to denied', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) => handler.resolve(
          Response(
            requestOptions: options,
            data: {
              'data': [
                {
                  'idModFront': 8,
                  'codigoFront': 'VENTAS',
                  'nombreFront': 'Ventas',
                  'idModulo': 2006,
                  'codigoBackend': 'MOD_VENTAS',
                  'nombreBackend': 'Ventas',
                  'canRead': true,
                  'canCreate': false,
                  'canUpdate': false,
                  'canDelete': false,
                  'activo': true,
                },
              ],
            },
          ),
        ),
      ),
    );

    final permission = (await AccessApi(
      dio,
    ).fetchFrontCrudPermissions(12)).single;
    final denied = const FrontCrudPermission(
      idModFront: 8,
      codigoFront: 'VENTAS',
      nombreFront: 'Ventas',
      idModulo: 2006,
      codigoBackend: 'MOD_VENTAS',
      nombreBackend: 'Ventas',
    );

    expect(permission.canRead, isTrue);
    expect(permission.canCreate, isFalse);
    expect(denied.toApiJson(), {
      'idModFront': 8,
      'idModulo': 2006,
      'canRead': false,
      'canCreate': false,
      'canUpdate': false,
      'canDelete': false,
      'activo': false,
    });
    expect(denied.samePairAs(permission), isTrue);
    expect(denied.samePairAs(denied.copyWith(canRead: true)), isTrue);
  });

  test(
    'GET keeps current matrix and permission snapshot for Front editor',
    () async {
      const permission = FrontCrudPermission(
        idModFront: 8,
        codigoFront: 'VENTAS',
        nombreFront: 'Ventas',
        idModulo: 2006,
        codigoBackend: 'MOD_VENTAS',
        nombreBackend: 'Ventas',
        canRead: true,
        activo: true,
      );
      final requests = <RequestOptions>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      ...permission.toApiJson(),
                      'codigoFront': permission.codigoFront,
                      'nombreFront': permission.nombreFront,
                      'codigoBackend': permission.codigoBackend,
                      'nombreBackend': permission.nombreBackend,
                    },
                  ],
                },
              ),
            );
          },
        ),
      );

      final permissions = await AccessApi(dio).fetchFrontCrudPermissions(12);

      expect(requests.single.method, 'GET');
      expect(requests.single.path, '/access/grupos-front/12/permisos-crud');
      expect(permissions, hasLength(1));
      expect(permissions.single.idModulo, permission.idModulo);
      expect(permissions.single.canRead, isTrue);
    },
  );

  testWidgets('group CRUD configura Front sin seleccionar Backend', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'data': [
                  {
                    'idModFront': 8,
                    'activo': true,
                    'candidatos': [
                      {
                        'codigo': 'MOD_VENTAS',
                        'idModulo': 2006,
                        'activo': true,
                        'ambiguo': false,
                      },
                    ],
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, groupId) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: 'PV',
              ),
            ],
          ),
          backendModulosProvider.overrideWith(
            (ref) async => [
              const AccessModulo(
                id: 2006,
                codigo: 'MOD_VENTAS',
                nombre: 'Ventas',
                activo: true,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, groupId) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    expect(find.text('Módulo Backend'), findsNothing);
    expect(
      find.textContaining('Los permisos aplican a este grupo'),
      findsOneWidget,
    );
    expect(find.textContaining('módulos Backend: MOD_VENTAS'), findsOneWidget);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Leer (R)'))
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('inicializa y guarda la unión de banderas CRUD entre Backend', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const readCreate = FrontCrudPermission(
      idModFront: 8,
      codigoFront: 'VENTAS',
      nombreFront: 'Ventas',
      idModulo: 2006,
      codigoBackend: 'MOD_VENTAS',
      nombreBackend: 'Ventas',
      canRead: true,
      canCreate: true,
      activo: true,
    );
    const updateDelete = FrontCrudPermission(
      idModFront: 8,
      codigoFront: 'VENTAS',
      nombreFront: 'Ventas',
      idModulo: 2007,
      codigoBackend: 'MOD_VENTAS_DETALLE',
      nombreBackend: 'Detalle de ventas',
      canUpdate: true,
      canDelete: true,
      activo: true,
    );
    var permissionLoads = 0;
    const query = EffectiveFrontCrudQuery(
      frontCode: 'VENTAS',
      backendCode: 'MOD_VENTAS',
    );
    final savedRequests = <RequestOptions>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'PUT') savedRequests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'data': [
                  {
                    'idModFront': 8,
                    'activo': true,
                    'candidatos': [
                      {
                        'codigo': 'MOD_VENTAS',
                        'idModulo': 2006,
                        'activo': true,
                        'ambiguo': false,
                      },
                      {
                        'codigo': 'MOD_VENTAS_DETALLE',
                        'idModulo': 2007,
                        'activo': true,
                        'ambiguo': false,
                      },
                    ],
                  },
                ],
              },
            ),
          );
        },
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          effectiveFrontCrudPermissionProvider.overrideWith((ref, query) async {
            permissionLoads++;
            return EffectiveFrontCrudPermission(canRead: permissionLoads > 1);
          }),
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, groupId) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: 'PV',
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, groupId) async => [readCreate, updateDelete],
          ),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            final permission = ref.watch(
              effectiveFrontCrudPermissionProvider(query),
            );
            return MaterialApp(
              home: Stack(
                children: [
                  const GruposFrontPage(),
                  Text(
                    permission.asData?.value.canRead == true
                        ? 'refreshed'
                        : 'initial',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('MOD_VENTAS, MOD_VENTAS_DETALLE'),
      findsOneWidget,
    );

    for (final flag in [
      'Leer (R)',
      'Crear (C)',
      'Actualizar (U)',
      'Eliminar (D)',
    ]) {
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, flag))
            .selected,
        isTrue,
      );
    }
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );

    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('refreshed'), findsOneWidget);
    expect(permissionLoads, greaterThan(1));
    expect(savedRequests, hasLength(1));
    expect(
      savedRequests.single.path,
      '/access/grupos-front/12/permisos-crud-front',
    );
    expect(savedRequests.single.data, {
      'idModFront': 8,
      'canRead': true,
      'canCreate': true,
      'canUpdate': true,
      'canDelete': true,
      'activo': true,
      'preserveInactiveMaximum': false,
      'expectedPermisos': [readCreate.toApiJson(), updateDelete.toApiJson()],
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('describe CRUD y sucursal de artículos', (tester) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'data': [
                  {
                    'idModFront': 7,
                    'activo': true,
                    'candidatos': [
                      {'idModulo': 2026, 'activo': true, 'ambiguo': false},
                    ],
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Catálogo', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 7,
                codigo: 'DAT_JAA_CAT',
                nombre: 'Catálogo',
                depto: null,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'DAT_ART valida permiso y sucursal: R para lectura, R+C para altas, R+U para cambios y R+D para bajas.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'conserva banderas inactivas al presentar un módulo sin permisos activos',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 8,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2006, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            usersAdminCapabilityProvider.overrideWith((ref) async => true),
            accessApiProvider.overrideWith((ref) => AccessApi(dio)),
            frontGruposProvider.overrideWith(
              (ref) async => [
                const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
              ],
            ),
            frontGroupModulesProvider.overrideWith(
              (ref, id) async => [
                const FrontModuloRef(
                  id: 8,
                  codigo: 'VENTAS',
                  nombre: 'Ventas',
                  depto: 'PV',
                ),
              ],
            ),
            frontCrudPermissionsProvider.overrideWith(
              (ref, id) async => [
                const FrontCrudPermission(
                  idModFront: 8,
                  codigoFront: 'VENTAS',
                  nombreFront: 'Ventas',
                  idModulo: 2006,
                  codigoBackend: 'MOD_VENTAS',
                  nombreBackend: 'Ventas',
                  canCreate: true,
                  activo: false,
                ),
              ],
            ),
          ],
          child: const MaterialApp(home: GruposFrontPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Configurar permisos CRUD'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Crear (C)'))
            .selected,
        isTrue,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('confirma conservación del máximo de permisos inactivos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <RequestOptions>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'data': [
                  {
                    'idModFront': 8,
                    'activo': true,
                    'candidatos': [
                      {'idModulo': 1, 'activo': true, 'ambiguo': false},
                      {'idModulo': 2, 'activo': true, 'ambiguo': false},
                    ],
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, id) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: 'PV',
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, id) async => [
              const FrontCrudPermission(
                idModFront: 8,
                codigoFront: 'VENTAS',
                nombreFront: 'Ventas',
                idModulo: 1,
                codigoBackend: 'A',
                nombreBackend: 'A',
                canRead: true,
                activo: true,
              ),
              const FrontCrudPermission(
                idModFront: 8,
                codigoFront: 'VENTAS',
                nombreFront: 'Ventas',
                idModulo: 2,
                codigoBackend: 'B',
                nombreBackend: 'B',
                canCreate: true,
                activo: false,
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    expect(find.textContaining('banderas adicionales (C)'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.widgetWithText(SwitchListTile, 'Permiso activo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revisar y conservar máximo'));
    await tester.pumpAndSettle();
    expect(find.text('Conservar máximo histórico'), findsOneWidget);
    expect(find.textContaining('se conservarán inactivas'), findsOneWidget);
    await tester.tap(find.text('Conservar máximo'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Leer (R)'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Revisar y conservar máximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Conservar máximo'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Leer (R)'))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.widgetWithText(SwitchListTile, 'Permiso activo'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Revisar y conservar máximo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('quedarán activas'), findsOneWidget);
    await tester.tap(find.text('Conservar máximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pumpAndSettle();
    final put = requests.singleWhere((request) => request.method == 'PUT');
    expect(put.data['preserveInactiveMaximum'], isTrue);
    expect(put.data['canCreate'], isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('409 cierra editor obsoleto y pide reabrir permisos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'GET') {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 8,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2006, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          } else {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(requestOptions: options, statusCode: 409),
              ),
            );
          }
        },
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, groupId) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: 'PV',
              ),
            ],
          ),
          backendModulosProvider.overrideWith(
            (ref) async => [
              const AccessModulo(
                id: 2006,
                codigo: 'MOD_VENTAS',
                nombre: 'Ventas',
                activo: true,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, groupId) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(
      find.textContaining('El grupo cambió. Se recargaron los permisos'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('error de guardado conserva editor para reintentar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'GET') {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'data': [
                    {
                      'idModFront': 8,
                      'activo': true,
                      'candidatos': [
                        {'idModulo': 2006, 'activo': true, 'ambiguo': false},
                      ],
                    },
                  ],
                },
              ),
            );
          } else {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(requestOptions: options, statusCode: 500),
              ),
            );
          }
        },
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersAdminCapabilityProvider.overrideWith((ref) async => true),
          accessApiProvider.overrideWith((ref) => AccessApi(dio)),
          frontGruposProvider.overrideWith(
            (ref) async => [
              const AccessGrupoFront(id: 12, nombre: 'Ventas', activo: true),
            ],
          ),
          frontGroupModulesProvider.overrideWith(
            (ref, groupId) async => [
              const FrontModuloRef(
                id: 8,
                codigo: 'VENTAS',
                nombre: 'Ventas',
                depto: 'PV',
              ),
            ],
          ),
          backendModulosProvider.overrideWith(
            (ref) async => [
              const AccessModulo(
                id: 2006,
                codigo: 'MOD_VENTAS',
                nombre: 'Ventas',
                activo: true,
              ),
            ],
          ),
          frontCrudPermissionsProvider.overrideWith(
            (ref, groupId) async => <FrontCrudPermission>[],
          ),
        ],
        child: const MaterialApp(home: GruposFrontPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Configurar permisos CRUD'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text(
        'No se pudieron guardar los permisos. Vuelve a cargar el grupo y verifica la configuración.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Guardar'),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
}
