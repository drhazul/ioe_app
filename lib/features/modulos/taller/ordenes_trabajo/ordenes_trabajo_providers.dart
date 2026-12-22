import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'ordenes_trabajo_api.dart';
import 'ordenes_trabajo_models.dart';

final ordenesTrabajoApiProvider = Provider<OrdenesTrabajoApi>(
  (ref) => OrdenesTrabajoApi(ref.read(dioProvider)),
);

const ordenesTrabajoCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoCrudQuery);

const ordenesTrabajoVencerCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORDENES_VENCER',
  backendCode: 'ordenes-trabajo',
);

final ordenesTrabajoVencerCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoVencerCrudQuery);

const ordenesTrabajoTerminadoCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_TRABAJO_TERMINADO',
  backendCode: 'ordenes-trabajo',
);

final ordenesTrabajoTerminadoCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoTerminadoCrudQuery);

const ordenesTrabajoEnviarCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_ENVIAR',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoEnviarCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoEnviarCrudQuery);

const ordenesTrabajoRecibirCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_RECIBIR',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoRecibirCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoRecibirCrudQuery);

const ordenesTrabajoAsignarCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_ASIGNAR',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoAsignarCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoAsignarCrudQuery);

const ordenesTrabajoRegresarTiendaCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_REGRESAR_TIENDA',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoRegresarTiendaCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoRegresarTiendaCrudQuery);

const ordenesTrabajoEntregarCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_ENTREGAR',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoEntregarCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoEntregarCrudQuery);

const ordenesTrabajoReportCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_REP',
  backendCode: 'ordenes-trabajo',
);

final ordenesTrabajoReportCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoReportCrudQuery);

const ordenesTrabajoEstadoCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_ESTADO',
  backendCode: 'ordenes-trabajo',
);

final ordenesTrabajoEstadoCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoEstadoCrudQuery);

const ordenesTrabajoEntregadasCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'DAT_JAO_ORD_ENTREGADAS',
  backendCode: 'ordenes-trabajo',
);
final ordenesTrabajoEntregadasCrudPermissionProvider =
    effectiveFrontCrudPermissionProvider(ordenesTrabajoEntregadasCrudQuery);

final ordenesTrabajoFilterProvider =
    StateProvider.family<OrdenesTrabajoFilter, OrdenesTrabajoPanelMode>(
      (ref, panelMode) => OrdenesTrabajoFilter(
        panelMode: panelMode,
        pageSize: panelMode == OrdenesTrabajoPanelMode.estado ? 20 : 25,
      ),
    );

final ordenesTrabajoReportFilterProvider = StateProvider<OrdenesTrabajoFilter>(
  (ref) => const OrdenesTrabajoFilter(
    panelMode: OrdenesTrabajoPanelMode.operativo,
    reportMode: true,
  ),
);

final ordenesTrabajoVencerFilterProvider = StateProvider<OrdenesTrabajoFilter>(
  (ref) => const OrdenesTrabajoFilter(
    panelMode: OrdenesTrabajoPanelMode.estado,
    ordenesVencerMode: true,
  ),
);

final ordenesTrabajoEnviarRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoRecibirRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoEntregarRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoAsignarRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoTrabajoTerminadoRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoIncidenciaRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoRegresarTiendaRelacionProvider =
    StateProvider<List<OrdenTrabajoEnviarRelacionItem>>(
      (ref) => const <OrdenTrabajoEnviarRelacionItem>[],
    );

final ordenesTrabajoPanelProvider = FutureProvider.autoDispose
    .family<OrdenTrabajoPanelResponse, OrdenesTrabajoPanelMode>((
      ref,
      panelMode,
    ) async {
      if (panelMode == OrdenesTrabajoPanelMode.operativo ||
          panelMode == OrdenesTrabajoPanelMode.anulados) {
        final permission = await ref.watch(
          ordenesTrabajoCrudPermissionProvider.future,
        );
        if (!permission.canRead) {
          throw StateError('Sin permiso de lectura para Órdenes de Trabajo.');
        }
      }
      if (panelMode == OrdenesTrabajoPanelMode.estado) {
        final permission = await ref.watch(
          ordenesTrabajoEstadoCrudPermissionProvider.future,
        );
        if (!permission.canRead) {
          throw StateError('Sin permiso de lectura para Consulta Estado.');
        }
      }
      if (panelMode == OrdenesTrabajoPanelMode.entregadas) {
        final permission = await ref.watch(
          ordenesTrabajoEntregadasCrudPermissionProvider.future,
        );
        if (!permission.canRead) {
          throw StateError('Sin permiso de lectura para Órdenes Entregadas.');
        }
      }
      final api = ref.read(ordenesTrabajoApiProvider);
      final filterProvider = ordenesTrabajoFilterProvider(panelMode);
      final filter = ref.watch(filterProvider);
      return api.fetchPanel(filter);
    });

final ordenesTrabajoReportPanelProvider =
    FutureProvider.autoDispose<OrdenTrabajoPanelResponse>((ref) async {
      final permission = await ref.watch(
        ordenesTrabajoReportCrudPermissionProvider.future,
      );
      if (!permission.canRead) {
        throw StateError('Sin permiso de lectura para Reportes de Taller.');
      }
      final api = ref.read(ordenesTrabajoApiProvider);
      final filter = ref.watch(ordenesTrabajoReportFilterProvider);
      return api.fetchPanel(filter);
    });

final ordenesTrabajoVencerPanelProvider =
    FutureProvider.autoDispose<OrdenTrabajoPanelResponse>((ref) async {
      final permission = await ref.watch(
        ordenesTrabajoVencerCrudPermissionProvider.future,
      );
      if (!permission.canRead) {
        throw StateError('Sin permiso de lectura para órdenes a vencer.');
      }
      final api = ref.read(ordenesTrabajoApiProvider);
      final filter = ref.watch(ordenesTrabajoVencerFilterProvider);
      return api.fetchPanel(filter);
    });

final ordenTrabajoDetalleProvider = FutureProvider.autoDispose
    .family<OrdenTrabajoDetalleResponse, String>((ref, iord) async {
      final api = ref.read(ordenesTrabajoApiProvider);
      return api.fetchDetail(iord.trim());
    });
