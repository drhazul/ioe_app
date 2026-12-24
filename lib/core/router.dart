import '../features/masterdata/access/access_policy.dart';
import 'facturacion_routes.dart';
import 'env.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/login/login_page.dart';
import '../features/login/force_change_password_page.dart';
import '../features/home/home_page.dart';
import '../features/home/home_models.dart';
import '../features/home/home_providers.dart';
import '../features/masterdata/masterdata_page.dart';
import '../features/masterdata/access/access_page.dart';
import '../features/masterdata/access/modulos_backend_page.dart';
import '../features/masterdata/access/grupos_backend_page.dart';
import '../features/masterdata/access/grupos_front_page.dart';
import '../features/masterdata/access/enrolamiento_front_page.dart';
import '../features/masterdata/access/enrolamiento_front_usuario_page.dart';
import '../features/masterdata/suc_colab_acceso/suc_colab_acceso_page.dart';
import '../features/masterdata/suc_colab_acceso/suc_colab_acceso_form_page.dart';
import '../features/masterdata/roles/roles_page.dart';
import '../features/masterdata/roles/role_form_page.dart';
import '../features/masterdata/deptos/deptos_page.dart';
import '../features/masterdata/deptos/depto_form_page.dart';
import '../features/masterdata/users/users_page.dart';
import '../features/masterdata/users/user_form_page.dart';
import '../features/masterdata/empresas/empresas_page.dart';
import '../features/masterdata/empresas/empresa_configuracion_page.dart';
import '../features/masterdata/empresas/empresa_form_page.dart';
import '../features/masterdata/empresas/entidades_fiscales_page.dart';
import '../features/masterdata/datmodulos/datmodulos_page.dart';
import '../features/masterdata/datmodulos/datmodulo_form_page.dart';
import '../features/masterdata/access_reg_suc/access_reg_suc_page.dart';
import '../features/masterdata/access_reg_suc/access_reg_suc_form_page.dart';
import '../features/masterdata/cat_ctas/presentation/cat_ctas_list_page.dart';
import '../features/masterdata/cat_ctas/presentation/cat_ctas_form_page.dart';
import '../features/masterdata/ord_flujo_vis/ord_flujo_vis_page.dart';
import '../features/masterdata/ord_flujo_vis/ord_flujo_vis_form_page.dart';
import '../features/masterdata/dat_form/dat_form_page.dart';
import '../features/masterdata/dat_form/dat_form_form_page.dart';
import '../features/masterdata/datos_maestros/datos_maestros_screen.dart';
import '../features/masterdata/parametros/session_timeout_page.dart';
import '../features/modulos/inventarios/inventarios_page.dart';
import '../features/modulos/inventarios/inventario_form_page.dart';
import '../features/modulos/inventarios/inventario_det_page.dart';
import '../features/modulos/inventarios/captura/captura_page.dart';
import '../features/modulos/inventarios/captura/detalle_captura_page.dart';
import '../features/modulos/catalogo/datart_page.dart';
import '../features/modulos/catalogo/jerarquias/jrq_page.dart';
import '../features/modulos/mb51/mb51_consultas_page.dart';
import '../features/modulos/mb51/mb51_resultados_page.dart';
import '../features/modulos/mb51/mb51_models.dart';
import '../features/modulos/mb52/mb52_consultas_page.dart';
import '../features/modulos/mb52/mb52_resultados_page.dart';
import '../features/modulos/mb52/mb52_models.dart';
import '../features/modulos/ctrl_ctas/ctrl_ctas_models.dart';
import '../features/modulos/ctrl_ctas/ctrl_ctas_consulta_page.dart';
import '../features/modulos/ctrl_ctas/ctrl_ctas_resumen_cliente_page.dart';
import '../features/modulos/pagos_servicios/ps_panel_page.dart';
import '../features/modulos/pagos_servicios/ps_detalle_page.dart';
import '../features/modulos/pagos_servicios/ps_pago_page.dart';
import '../features/modulos/cambio_forma_pago/cambio_forma_pago_auth_page.dart';
import '../features/modulos/cambio_forma_pago/cambio_forma_pago_panel_page.dart';
import '../features/modulos/retiros/retiros_panel_page.dart';
import '../features/modulos/retiros/retiro_detalle_page.dart';
import '../features/modulos/retiros/retiro_efectivo_page.dart';
import '../features/modulos/taller/ordenes_trabajo/ordenes_trabajo_action_page.dart';
import '../features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';
import '../features/modulos/taller/ordenes_trabajo/ordenes_trabajo_page.dart';
import '../features/modulos/taller/ordenes_trabajo/ordenes_vencer_page.dart';
import '../features/modulos/taller/ordenes_trabajo/mermas_autorizadas_page.dart';
import '../features/modulos/taller/colaboradores_taller/colaboradores_taller_page.dart';
import '../features/modulos/facturacion/facturacion_page.dart';
import '../features/modulos/facturacion/facturacionview_page.dart';
import '../features/modulos/facturacion/facturacion_sreqf_page.dart';
import '../features/modulos/facturacion/factura_mtto_cliente_page.dart';
import '../features/modulos/facturacion/csd/csd_page.dart';
import '../features/modulos/facturacion/Pruebas_api/facturacion_quadrum_page.dart';
import '../features/modulos/facturacion/Pruebas_api/cfdi_correo_page.dart';
import '../features/modulos/estado_cajon/app/estado_cajon_page.dart';
import '../features/modulos/caja_general/app/caja_general_page.dart';
import '../features/modulos/caja_general/app/entrega_opv_page.dart';
import '../features/modulos/caja_general/app/entrega_global_page.dart';
import '../features/modulos/punto_venta/punto_venta_home_page.dart';
import '../features/modulos/punto_venta/clientes/clientes_page.dart';
import '../features/modulos/punto_venta/clientes/cliente_form_page.dart';
import '../features/modulos/punto_venta/cotizaciones/cotizaciones_page.dart';
import '../features/modulos/punto_venta/cotizaciones/cotizacion_form_page.dart';
import '../features/modulos/punto_venta/cotizaciones/detalle_cot/detalle_cot_page.dart';
import '../features/modulos/punto_venta/cotizaciones/pago/pago_cotizacion_page.dart';
import '../features/modulos/punto_venta/cotizaciones/pago/ref_detalle/ref_detalle_models.dart';
import '../features/modulos/punto_venta/cotizaciones/pago/ref_detalle/ref_detalle_page.dart';
import '../features/modulos/punto_venta/devoluciones/devoluciones_page.dart';
import '../features/modulos/punto_venta/devoluciones/detalle/detalle_devolucion_page.dart';
import '../features/modulos/punto_venta/devoluciones/detalle/detalle_devolucion_resumen_page.dart';
import '../features/modulos/punto_venta/devoluciones/pago/pago_devolucion_page.dart';
import '../features/modulos/punto_venta/promociones/promociones_page.dart';
import '../features/modulos/punto_venta/reimprticket/reimpresion_page.dart';
import '../features/modulos/merma/presentation/pages/merma_auditoria_page.dart';
import '../features/modulos/merma/presentation/pages/merma_consulta_detail_page.dart';
import '../features/modulos/merma/presentation/pages/merma_consulta_page.dart';
import '../features/modulos/merma/presentation/pages/merma_detail_page.dart';
import '../features/modulos/merma/presentation/pages/merma_gestion_page.dart';
import '../features/modulos/merma/presentation/pages/merma_reportes_page.dart';
import '../features/modulos/transferencias/presentation/pages/transferencia_detail_page.dart';
import '../features/modulos/transferencias/presentation/pages/transferencias_page.dart';
import '../features/modulos/transferencias/presentation/pages/transferencias_reportes_page.dart';
import '../features/modulos/traspasos_almacenes/presentation/pages/traspasos_almacenes_page.dart';
import '../features/modulos/taller/insumos/dat_jao_insumo_page.dart';
import '../features/modulos/sugeridos/presentation/pages/ordenes_compra_page.dart';
import '../features/modulos/sugeridos/presentation/pages/sugeridos_page.dart';
import '../features/modulos/recepciones/presentation/pages/recepciones_page.dart';
import '../features/modulos/recepciones/presentation/pages/recepcion_detail_page.dart';
import '../features/modulos/devoluciones_proveedor/presentation/pages/devoluciones_proveedor_page.dart';
import '../features/modulos/devoluciones_proveedor/presentation/pages/devolucion_proveedor_detail_page.dart';
import '../features/modulos/ventas/ventas_read_gate.dart';
import '../features/modulos/ventas/ventas_page.dart';
import '../features/modulos/ventas/ventas_clientes_page.dart';
import '../features/modulos/ventas/ventas_cliente_analisis_page.dart';
import '../features/modulos/ventas/ventas_models.dart';
import '../features/modulos/ventas/ventas_productos_clientes_page.dart';
import '../features/modulos/ventas/ventas_rendimiento_productos_page.dart';
import '../features/modulos/ventas/ventas_proyeccion_page.dart';
import '../features/modulos/ventas/ventas_riesgo_clientes_page.dart';
import 'sucursales_admin_routes.dart';

import 'auth/auth_controller.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authControllerProvider);
  final authController = ref.watch(authControllerProvider.notifier);
  final homeModulesAsync = ref.watch(homeModulesProvider);

  List<GoRoute> accessRoutes() => [
    GoRoute(
      path: 'modulos-back',
      builder: (c, s) => const AccessConfigPage(ModulosBackendPage()),
    ),
    GoRoute(
      path: 'grupos-back',
      builder: (c, s) => const AccessConfigPage(GruposBackendPage()),
    ),
    GoRoute(
      path: 'mod-front',
      builder: (c, s) => const AccessConfigPage(
        DatmodulosPage(baseRoute: '/masterdata/access/mod-front'),
      ),
      routes: [
        GoRoute(
          path: 'new',
          builder: (c, s) =>
              const AccessConfigPage(DatModuloFormPage(), write: true),
        ),
        GoRoute(
          path: ':modulo',
          builder: (c, s) => AccessConfigPage(
            DatModuloFormPage(modulo: s.pathParameters['modulo']),
            write: true,
          ),
        ),
      ],
    ),
    GoRoute(
      path: 'grupos-front',
      builder: (c, s) => const AccessConfigPage(GruposFrontPage()),
    ),
    GoRoute(
      path: 'enrolamiento-front',
      builder: (c, s) => const AccessConfigPage(EnrolamientoFrontPage()),
    ),
    GoRoute(
      path: 'enrolamiento-front-usr',
      builder: (c, s) => const AccessConfigPage(EnrolamientoFrontUsuarioPage()),
    ),
    GoRoute(
      path: 'suc-colab-acceso',
      builder: (c, s) => const TotalAccessPage(SucColabAccesoPage()),
      routes: [
        GoRoute(
          path: 'new',
          builder: (c, s) => const TotalAccessPage(SucColabAccesoFormPage()),
        ),
        GoRoute(
          path: ':id',
          builder: (c, s) => TotalAccessPage(
            SucColabAccesoFormPage(
              id: int.tryParse(s.pathParameters['id'] ?? ''),
            ),
          ),
        ),
      ],
    ),
  ];

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: GoRouterRefreshStream(
      ref.watch(authControllerProvider.notifier).stream,
    ),
    redirect: (context, state) {
      final loggingIn = state.matchedLocation == '/login';
      final changingPassword = state.matchedLocation == '/auth/change-password';
      if (auth.isLoading) return null;

      if (!auth.isAuthenticated) return loggingIn ? null : '/login';
      if (auth.mustChangePassword && !changingPassword) {
        return '/auth/change-password';
      }
      if (!auth.mustChangePassword && changingPassword) {
        return authController.takePendingTransferResumeLocation() ?? '/';
      }
      if (auth.isAuthenticated && loggingIn) {
        return authController.takePendingTransferResumeLocation() ?? '/';
      }

      if (_isFacturacionRoute(state.matchedLocation)) {
        if (homeModulesAsync.isLoading) return null;
        if (homeModulesAsync.hasError) return '/';
        final modules =
            homeModulesAsync.asData?.value.modulos ?? const <HomeModule>[];
        if (!hasFacturacionRouteAccess(state.matchedLocation, modules)) {
          return '/';
        }
      }

      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (c, s) => const LoginPage()),
      GoRoute(
        path: '/auth/change-password',
        builder: (c, s) => const ForceChangePasswordPage(),
      ),
      GoRoute(
        path: '/',
        builder: (c, s) => const HomePage(),
        routes: [
          GoRoute(
            path: 'masterdata',
            builder: (c, s) => const MasterDataPage(),
            routes: [
              GoRoute(
                path: 'access',
                builder: (c, s) => const AccessConfigPage(AccessPage()),
                routes: accessRoutes(),
              ),
              GoRoute(
                path: 'roles',
                builder: (c, s) => const TotalAccessPage(RolesPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const TotalAccessPage(RoleFormPage()),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) => TotalAccessPage(
                      RoleFormPage(
                        roleId: int.tryParse(s.pathParameters['id'] ?? ''),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'datmodulos',
                builder: (c, s) => const AccessConfigPage(DatmodulosPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const AccessConfigPage(
                      DatModuloFormPage(),
                      write: true,
                    ),
                  ),
                  GoRoute(
                    path: ':modulo',
                    builder: (c, s) => AccessConfigPage(
                      DatModuloFormPage(modulo: s.pathParameters['modulo']),
                      write: true,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'deptos',
                builder: (c, s) => const DeptosPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const DeptoFormPage(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) => DeptoFormPage(
                      deptoId: int.tryParse(s.pathParameters['id'] ?? ''),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'users',
                builder: (c, s) => const TotalAccessPage(UsersPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const TotalAccessPage(UserFormPage()),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) => TotalAccessPage(
                      UserFormPage(
                        userId: int.tryParse(s.pathParameters['id'] ?? ''),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'empresas',
                builder: (c, s) => const TotalAccessPage(EmpresasPage()),
                routes: [
                  GoRoute(
                    path: ':id/configuracion',
                    builder: (c, s) => TotalAccessPage(
                      EmpresaConfiguracionPage(
                        idempresa:
                            int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const TotalAccessPage(EmpresaFormPage()),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) => TotalAccessPage(
                      EmpresaFormPage(
                        idempresa: int.tryParse(s.pathParameters['id'] ?? ''),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'entidades-fiscales',
                redirect: (c, s) =>
                    !Env.developmentBusinessEnabled ? '/masterdata' : null,
                builder: (c, s) => const EntidadesFiscalesPage(),
              ),
              GoRoute(
                path: 'access-reg-suc',
                builder: (c, s) => const AccessConfigPage(AccessRegSucPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const AccessConfigPage(
                      AccessRegSucFormPage(),
                      write: true,
                    ),
                  ),
                  GoRoute(
                    path: ':modulo/:usuario/:suc',
                    builder: (c, s) {
                      final rawModulo = s.pathParameters['modulo'];
                      final rawUsuario = s.pathParameters['usuario'];
                      final rawSuc = s.pathParameters['suc'];
                      return AccessConfigPage(
                        AccessRegSucFormPage(
                          modulo: rawModulo == null
                              ? null
                              : Uri.decodeComponent(rawModulo),
                          usuario: rawUsuario == null
                              ? null
                              : Uri.decodeComponent(rawUsuario),
                          suc: rawSuc == null
                              ? null
                              : Uri.decodeComponent(rawSuc),
                        ),
                        write: true,
                      );
                    },
                  ),
                ],
              ),
              ...sucursalesAdminRoutes(),
              GoRoute(
                path: 'puestos',
                builder: (c, s) => const TotalAccessPage(RolesPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const TotalAccessPage(RoleFormPage()),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) => TotalAccessPage(
                      RoleFormPage(
                        roleId: int.tryParse(s.pathParameters['id'] ?? ''),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'ord-flujo-vis',
                builder: (c, s) => const TotalAccessPage(OrdFlujoVisPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) =>
                        const TotalAccessPage(OrdFlujoVisFormPage()),
                  ),
                  GoRoute(
                    path: ':id',
                    redirect: (c, s) =>
                        (int.tryParse(s.pathParameters['id']!) ?? 0) > 0
                        ? null
                        : '/masterdata/ord-flujo-vis',
                    builder: (c, s) => TotalAccessPage(
                      OrdFlujoVisFormPage(
                        id: int.parse(s.pathParameters['id']!),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'cat-ctas',
                builder: (c, s) => const TotalAccessPage(CatCtasListPage()),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const TotalAccessPage(CatCtasFormPage()),
                  ),
                  GoRoute(
                    path: ':cta',
                    builder: (c, s) => TotalAccessPage(
                      CatCtasFormPage(
                        cta: s.pathParameters['cta'] == null
                            ? null
                            : Uri.decodeComponent(s.pathParameters['cta']!),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'dat-form-admin',
                builder: (c, s) =>
                    const TotalAccessPage(DatFormPage(admin: true)),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const DatFormFormPage(admin: true),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) {
                      final id = int.tryParse(s.pathParameters['id'] ?? '');
                      if (id == null || id <= 0) {
                        return const Scaffold(
                          body: Center(
                            child: Text(
                              'Identificador de forma de pago inválido.',
                            ),
                          ),
                        );
                      }
                      return DatFormFormPage(admin: true, idform: id);
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'dat-form',
                builder: (c, s) => const TotalAccessPage(DatFormPage()),
                routes: [
                  GoRoute(
                    path: ':id',
                    redirect: (c, s) =>
                        '/masterdata/dat-form-admin/${Uri.encodeComponent(s.pathParameters['id']!)}',
                  ),
                ],
              ),
              GoRoute(
                path: 'datos-maestros',
                builder: (c, s) => const TotalAccessPage(DatosMaestrosScreen()),
              ),
              GoRoute(
                path: 'parametros',
                builder: (c, s) =>
                    const AdminCapabilityPage(SessionTimeoutPage()),
              ),
            ],
          ),
          GoRoute(
            path: 'estado-cajon',
            builder: (c, s) => const EstadoCajonPage(),
          ),
          GoRoute(
            path: 'caja-general',
            builder: (c, s) => const CajaGeneralPage(),
            routes: [
              GoRoute(
                path: 'opv',
                builder: (c, s) {
                  final now = DateTime.now();
                  final suc = (s.uri.queryParameters['suc'] ?? '').trim();
                  final opv = (s.uri.queryParameters['opv'] ?? '').trim();
                  final tipo = (s.uri.queryParameters['tipo'] ?? 'GLOBAL')
                      .trim()
                      .toUpperCase();
                  final fcn = (s.uri.queryParameters['fcn'] ?? '').trim();
                  final fecha = _parseSqlDateOrNow(fcn, now);
                  return EntregaOpvPage(
                    suc: suc,
                    opv: opv,
                    fecha: fecha,
                    tipo: tipo.isEmpty ? 'GLOBAL' : tipo,
                  );
                },
              ),
              GoRoute(
                path: 'global',
                builder: (c, s) {
                  final now = DateTime.now();
                  final suc = (s.uri.queryParameters['suc'] ?? '').trim();
                  final tipo = (s.uri.queryParameters['tipo'] ?? 'GLOBAL')
                      .trim()
                      .toUpperCase();
                  final fcn = (s.uri.queryParameters['fcn'] ?? '').trim();
                  final fecha = _parseSqlDateOrNow(fcn, now);
                  return EntregaGlobalPage(
                    suc: suc,
                    fecha: fecha,
                    tipo: tipo.isEmpty ? 'GLOBAL' : tipo,
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: 'entrega-cajas',
            builder: (c, s) => const CajaGeneralPage(),
          ),
          GoRoute(
            path: 'inventarios',
            builder: (c, s) => const InventariosPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (c, s) => const InventarioFormPage(),
              ),
              GoRoute(
                path: 'captura',
                builder: (c, s) => const CapturaInventarioPage(),
              ),
              GoRoute(
                path: ':cont/captura/detalle',
                builder: (c, s) =>
                    DetalleCapturaPage(cont: s.pathParameters['cont']),
              ),
              GoRoute(
                path: 'captura/detalle',
                builder: (c, s) => const DetalleCapturaPage(),
              ),
              GoRoute(
                path: ':cont/det',
                builder: (c, s) =>
                    InventarioDetallePage(cont: s.pathParameters['cont'] ?? ''),
              ),
            ],
          ),
          GoRoute(
            path: 'catalogo',
            builder: (c, s) => const DatArtPage(),
            routes: [
              GoRoute(path: 'jerarquias', builder: (c, s) => const JrqPage()),
            ],
          ),
          GoRoute(
            path: 'mb51',
            builder: (c, s) => const Mb51ConsultasPage(),
            routes: [
              GoRoute(
                path: 'resultados',
                builder: (c, s) {
                  final extra = s.extra;
                  Mb51Filtros? filtros;
                  if (extra is Mb51Filtros) {
                    filtros = extra;
                  } else if (extra is Map) {
                    filtros = Mb51Filtros.fromJson(
                      Map<String, dynamic>.from(extra),
                    );
                  }
                  return Mb51ResultadosPage(filtros: filtros);
                },
              ),
            ],
          ),
          GoRoute(
            path: 'mb52',
            builder: (c, s) => const Mb52ConsultasPage(),
            routes: [
              GoRoute(
                path: 'resultados',
                builder: (c, s) {
                  final extra = s.extra;
                  Mb52Filtros? filtros;
                  if (extra is Mb52Filtros) {
                    filtros = extra;
                  } else if (extra is Map) {
                    filtros = Mb52Filtros.fromJson(
                      Map<String, dynamic>.from(extra),
                    );
                  }
                  return Mb52ResultadosPage(filtros: filtros);
                },
              ),
            ],
          ),
          GoRoute(
            path: 'ctrl-ctas',
            builder: (c, s) => const CtrlCtasConsultaPage(),
            routes: [
              GoRoute(
                path: 'resumen-cliente',
                builder: (c, s) {
                  final extra = s.extra;
                  CtrlCtasFiltros filtros = const CtrlCtasFiltros();
                  if (extra is CtrlCtasFiltros) {
                    filtros = extra;
                  } else if (extra is Map) {
                    filtros = CtrlCtasFiltros.fromJson(
                      Map<String, dynamic>.from(extra),
                    );
                  }
                  return CtrlCtasResumenClientePage(filtros: filtros);
                },
              ),
            ],
          ),
          GoRoute(
            path: 'consulta-cuentas',
            builder: (c, s) => const CtrlCtasConsultaPage(),
          ),
          GoRoute(
            path: 'ps',
            builder: (c, s) => const PsPanelPage(),
            routes: [
              GoRoute(
                path: ':idFol/pago',
                builder: (c, s) =>
                    PsPagoPage(idFol: s.pathParameters['idFol'] ?? ''),
              ),
              GoRoute(
                path: ':idFol',
                builder: (c, s) =>
                    PsDetallePage(idFol: s.pathParameters['idFol'] ?? ''),
              ),
            ],
          ),
          GoRoute(
            path: 'retiros',
            builder: (c, s) => const RetirosPanelPage(),
            routes: [
              GoRoute(
                path: 'efectivo/:idfor',
                builder: (c, s) => RetiroEfectivoPage(
                  idfor: s.pathParameters['idfor'] ?? '',
                  idret: (s.uri.queryParameters['idret'] ?? '').trim(),
                ),
              ),
              GoRoute(
                path: ':idret',
                builder: (c, s) =>
                    RetiroDetallePage(idret: s.pathParameters['idret'] ?? ''),
              ),
            ],
          ),
          GoRoute(
            path: 'cambio-forma-pago/auth',
            builder: (c, s) => const CambioFormaPagoAuthPage(),
          ),
          GoRoute(
            path: 'cambio-forma-pago',
            builder: (c, s) => const CambioFormaPagoPanelPage(),
          ),
          GoRoute(
            path: 'promociones',
            builder: (c, s) => const PromocionesPage(),
          ),
          GoRoute(
            path: 'modulos/merma/gestion',
            builder: (c, s) => const MermaGestionPage(),
            routes: [
              GoRoute(
                path: ':docmer',
                builder: (c, s) => MermaDetailPage(
                  docmer: s.pathParameters['docmer'] ?? '',
                  createdFromNew: s.uri.queryParameters['nuevo'] == '1',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'modulos/merma/auditoria',
            builder: (c, s) => const MermaAuditoriaPage(),
          ),
          GoRoute(
            path: 'modulos/merma/consulta',
            builder: (c, s) => const MermaConsultaPage(),
            routes: [
              GoRoute(
                path: ':docmer',
                builder: (c, s) => MermaConsultaDetailPage(
                  docmer: s.pathParameters['docmer'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'modulos/merma/reportes',
            builder: (c, s) => const MermaReportesPage(),
          ),
          GoRoute(
            path: 'modulos/traspasos-almacenes',
            builder: (c, s) => const TraspasosAlmacenesPage(),
          ),
          GoRoute(
            path: 'modulos/taller/insumos',
            builder: (c, s) => const DatJaoInsumoPage(),
          ),
          GoRoute(
            path: 'modulos/taller/insumos-maquilado',
            builder: (c, s) => const DatJaoInsumoPage(tipo: 'MAQUILADO'),
          ),
          GoRoute(
            path: 'modulos/taller/insumos-biselado',
            builder: (c, s) => const DatJaoInsumoPage(tipo: 'BISELADO'),
          ),
          GoRoute(
            path: 'modulos/transferencias',
            builder: (c, s) => const TransferenciasPage(),
            routes: [
              GoRoute(
                path: ':doc',
                builder: (c, s) =>
                    TransferenciaDetailPage(doc: s.pathParameters['doc'] ?? ''),
              ),
            ],
          ),
          GoRoute(
            path: 'modulos/transferencias-reportes',
            builder: (c, s) => const TransferenciasReportesPage(),
            routes: [
              GoRoute(
                path: ':doc',
                builder: (c, s) => TransferenciaDetailPage(
                  doc: s.pathParameters['doc'] ?? '',
                  reportMode: true,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'modulos/sugeridos',
            builder: (c, s) => SugeridosPage(
              initialSuc: (s.uri.queryParameters['suc'] ?? '').trim(),
              initialProv: int.tryParse(s.uri.queryParameters['prov'] ?? ''),
            ),
          ),
          GoRoute(
            path: 'modulos/ordenes-compra',
            builder: (c, s) => const OrdenesCompraPage(),
          ),
          GoRoute(
            path: 'modulos/recepciones',
            builder: (c, s) => const RecepcionesPage(),
          ),
          GoRoute(
            path: 'modulos/recepciones/:nped',
            builder: (c, s) =>
                RecepcionDetailPage(nped: s.pathParameters['nped'] ?? ''),
          ),
          GoRoute(
            path: 'modulos/devoluciones-proveedor',
            builder: (c, s) => const DevolucionesProveedorPage(),
            routes: [
              GoRoute(
                path: ':doc',
                builder: (c, s) => DevolucionProveedorDetailPage(
                  doc: s.pathParameters['doc'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'modulos/ventas',
            builder: (c, s) => const VentasReadGate(child: VentasPage()),
            routes: [
              GoRoute(
                path: 'clientes',
                builder: (c, s) =>
                    const VentasReadGate(child: VentasClientesPage()),
              ),
              GoRoute(
                path: 'clientes/analisis/:clienteId',
                builder: (c, s) => VentasReadGate(
                  child: VentasClienteAnalisisPage(
                    clienteId: s.pathParameters['clienteId'] ?? '',
                    cliente: s.uri.queryParameters['cliente'] ?? 'Cliente',
                    filtros: VentasFiltros(
                      desde:
                          DateTime.tryParse(
                            s.uri.queryParameters['desde'] ?? '',
                          ) ??
                          DateTime(DateTime.now().year, 1, 1),
                      hasta:
                          DateTime.tryParse(
                            s.uri.queryParameters['hasta'] ?? '',
                          ) ??
                          DateTime.now(),
                      suc: s.uri.queryParameters['suc'] ?? '',
                      producto: s.uri.queryParameters['producto'] ?? '',
                      productoId: s.uri.queryParameters['productoId'] ?? '',
                      granularidad:
                          s.uri.queryParameters['granularidad'] ?? 'ANUAL',
                      compararAnios:
                          s.uri.queryParameters['compararAnios'] ?? '',
                      periodos: s.uri.queryParameters['periodos'] ?? '',
                      excluirMeses: s.uri.queryParameters['excluirMeses'] ?? '',
                    ),
                  ),
                ),
              ),
              GoRoute(
                path: 'productos',
                builder: (c, s) =>
                    const VentasReadGate(child: VentasProductosClientesPage()),
              ),
              GoRoute(
                path: 'riesgo-clientes',
                builder: (c, s) =>
                    const VentasReadGate(child: VentasRiesgoClientesPage()),
              ),
              GoRoute(
                path: 'rendimiento-productos',
                builder: (c, s) => const VentasReadGate(
                  child: VentasRendimientoProductosPage(),
                ),
              ),
              GoRoute(
                path: 'proyeccion',
                builder: (c, s) =>
                    const VentasReadGate(child: VentasProyeccionPage()),
              ),
            ],
          ),
          GoRoute(
            path: 'punto-venta',
            builder: (c, s) => const PuntoVentaHomePage(),
            routes: [
              GoRoute(
                path: 'clientes',
                builder: (c, s) => const ClientesPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const ClienteFormPage(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (c, s) =>
                        ClienteFormPage(id: s.pathParameters['id']),
                  ),
                ],
              ),
              GoRoute(
                path: 'cotizaciones',
                builder: (c, s) => const CotizacionesPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (c, s) => const CotizacionFormPage(),
                  ),
                  GoRoute(
                    path: ':idfol/detalle',
                    builder: (c, s) =>
                        DetalleCotPage(idfol: s.pathParameters['idfol'] ?? ''),
                  ),
                  GoRoute(
                    path: ':idfol/pago',
                    builder: (c, s) {
                      final idfol = s.pathParameters['idfol'] ?? '';
                      final tipotran =
                          (s.uri.queryParameters['tipotran'] ?? 'VF').trim();
                      final rawRqfac = (s.uri.queryParameters['rqfac'] ?? '')
                          .trim()
                          .toLowerCase();
                      final rqfac = rawRqfac == '1' || rawRqfac == 'true';
                      return PagoCotizacionPage(
                        idfol: idfol,
                        initialTipoTran: tipotran,
                        initialRqfac: rqfac,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':idfol/ref-detalle',
                    builder: (c, s) {
                      final idfol = s.pathParameters['idfol'] ?? '';
                      final extra = s.extra;
                      RefDetallePageArgs? args;
                      if (extra is RefDetallePageArgs) {
                        args = extra;
                      } else if (extra is Map) {
                        args = RefDetallePageArgs.fromMap(
                          Map<String, dynamic>.from(extra),
                        );
                      }

                      if (args == null) {
                        return const Scaffold(
                          body: Center(
                            child: Text(
                              'No se recibieron datos para REF_DETALLE',
                            ),
                          ),
                        );
                      }
                      return RefDetallePage(args: args.copyWith(idfol: idfol));
                    },
                  ),
                  GoRoute(
                    path: ':idfol',
                    builder: (c, s) =>
                        CotizacionFormPage(idfol: s.pathParameters['idfol']),
                  ),
                ],
              ),
              GoRoute(
                path: 'devoluciones',
                builder: (c, s) => const DevolucionesPage(),
                routes: [
                  GoRoute(
                    path: ':idfolDev/detalle',
                    builder: (c, s) => DetalleDevolucionResumenPage(
                      idfolDev: s.pathParameters['idfolDev'] ?? '',
                    ),
                  ),
                  GoRoute(
                    path: ':idfolDev/pago',
                    builder: (c, s) => PagoDevolucionPage(
                      idfolDev: s.pathParameters['idfolDev'] ?? '',
                    ),
                  ),
                  GoRoute(
                    path: ':idfolDev',
                    builder: (c, s) => DetalleDevolucionPage(
                      idfolDev: s.pathParameters['idfolDev'] ?? '',
                    ),
                  ),
                ],
              ),
              GoRoute(path: 'promociones', redirect: (c, s) => '/promociones'),
              GoRoute(
                path: 'reimpresion-ticket',
                builder: (c, s) => const ReimpresionPage(),
              ),
            ],
          ),
          GoRoute(
            path: 'punto-de-venta',
            builder: (c, s) => const PuntoVentaHomePage(),
          ),
          GoRoute(path: 'proveedores', redirect: (c, s) => '/masterdata'),
          GoRoute(
            path: 'facturacion',
            builder: (c, s) => const FacturacionPage(),
          ),
          GoRoute(
            path: 'facturacion/mtto-clientes',
            builder: (c, s) => const FacturaMttoClientePage(),
          ),
          GoRoute(
            path: 'facturacion/mtto-clientes-credito',
            builder: (c, s) =>
                const FacturaMttoClientePage(mostrarCredito: true),
          ),
          GoRoute(path: 'facturacion/csd', builder: (c, s) => const CsdPage()),
          GoRoute(
            path: 'facturacion/pruebas',
            builder: (c, s) => const FacturacionQuadrumPage(),
          ),
          GoRoute(
            path: 'facturacion/correo',
            builder: (c, s) => const CfdiCorreoPage(),
          ),
          GoRoute(
            path: 'facturacion-view',
            builder: (c, s) => const FacturacionViewPage(),
          ),
          GoRoute(
            path: 'facturacion-sreqf',
            builder: (c, s) => const FacturacionSREQFPage(),
          ),
          GoRoute(
            path: 'taller/mermas-autorizadas',
            builder: (c, s) => const MermasAutorizadasPage(),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo',
            builder: (c, s) => const OrdenesTrabajoPage(
              panelMode: OrdenesTrabajoPanelMode.operativo,
            ),
          ),
          GoRoute(
            path: 'taller/colaboradores',
            builder: (c, s) => const ColaboradoresTallerPage(),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/enviar',
            builder: (c, s) => const OrdenesTrabajoActionPage(
              action: OrdenesTrabajoInitialAction.enviar,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/asignar',
            builder: (c, s) => const OrdenesTrabajoActionPage(
              action: OrdenesTrabajoInitialAction.asignar,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/regresar-tienda',
            builder: (c, s) => const OrdenesTrabajoActionPage(
              action: OrdenesTrabajoInitialAction.regresarTienda,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/recibir',
            builder: (c, s) => const OrdenesTrabajoActionPage(
              action: OrdenesTrabajoInitialAction.recibir,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/trabajo-terminado',
            builder: (c, s) => const OrdenesTrabajoActionPage(
              action: OrdenesTrabajoInitialAction.trabajoTerminado,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/entregar',
            builder: (c, s) => const OrdenesTrabajoActionPage(
              action: OrdenesTrabajoInitialAction.entregar,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/anulados',
            builder: (c, s) => const OrdenesTrabajoPage(
              panelMode: OrdenesTrabajoPanelMode.anulados,
            ),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/estado',
            builder: (c, s) {
              final isReportesTaller =
                  s.uri.queryParameters['vista'] == 'reportes-taller';
              return OrdenesTrabajoPage(
                panelMode: isReportesTaller
                    ? OrdenesTrabajoPanelMode.operativo
                    : OrdenesTrabajoPanelMode.estado,
                isReportesTaller: isReportesTaller,
              );
            },
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/vencer',
            builder: (c, s) => const OrdenesVencerPage(),
          ),
          GoRoute(
            path: 'taller/ordenes-trabajo/entregadas',
            builder: (c, s) => const OrdenesTrabajoPage(
              panelMode: OrdenesTrabajoPanelMode.entregadas,
            ),
          ),
        ],
      ),
    ],
  );
});

bool _isFacturacionRoute(String location) {
  return location == '/facturacion' ||
      location.startsWith('/facturacion/') ||
      location == '/facturacion/mtto-clientes' ||
      location.startsWith('/facturacion/mtto-clientes/') ||
      location == '/facturacion-view' ||
      location.startsWith('/facturacion-view/') ||
      location == '/facturacion-sreqf' ||
      location.startsWith('/facturacion-sreqf/');
}

/// Helper para refrescar go_router desde Riverpod (stream)
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

DateTime _parseSqlDateOrNow(String raw, DateTime now) {
  final text = raw.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
    return DateTime(now.year, now.month, now.day);
  }
  final parts = text.split('-').map(int.parse).toList(growable: false);
  final parsed = DateTime(parts[0], parts[1], parts[2]);
  if (parsed.year != parts[0] ||
      parsed.month != parts[1] ||
      parsed.day != parts[2]) {
    return DateTime(now.year, now.month, now.day);
  }
  return parsed;
}
