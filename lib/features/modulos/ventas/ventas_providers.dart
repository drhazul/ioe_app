import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';

import 'ventas_api.dart';
import 'ventas_models.dart';

final ventasApiProvider = Provider<VentasApi>(
  (ref) => VentasApi(ref.read(dioProvider)),
);

const ventasCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'MOD_VENTAS',
  backendCode: 'MOD_VENTAS',
);

final ventasCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  ventasCrudQuery,
);

Future<EffectiveFrontCrudPermission> requireVentasRead(
  Future<EffectiveFrontCrudPermission> permissionFuture,
) async {
  final permission = await permissionFuture;
  if (!permission.canRead) {
    throw StateError('No tienes permiso de lectura para ventas.');
  }
  return permission;
}

Future<EffectiveFrontCrudPermission> requireVentasProjectionUpdate(
  Future<EffectiveFrontCrudPermission> permissionFuture,
) async {
  final permission = await permissionFuture;
  if (!permission.canRead || !permission.canCreate || !permission.canUpdate) {
    throw StateError(
      'No tienes permiso para actualizar proyecciones de ventas.',
    );
  }
  return permission;
}

Future<void> saveVentasProjectionConfig({
  required Future<EffectiveFrontCrudPermission> permissionFuture,
  required VentasApi api,
  required int anioObjetivo,
  String suc = '',
  required double conservador,
  required double base,
  required double optimista,
}) async {
  await requireVentasProjectionUpdate(permissionFuture);
  await api.saveProyeccionConfig(
    anioObjetivo: anioObjetivo,
    suc: suc,
    conservador: conservador,
    base: base,
    optimista: optimista,
  );
}

final ventasResumenProvider = FutureProvider.autoDispose
    .family<VentasResumen, VentasFiltros>((ref, filtros) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref.read(ventasApiProvider).fetchResumen(filtros);
    });

final ventasClientesProvider = FutureProvider.autoDispose
    .family<List<VentasClienteMes>, VentasFiltros>((ref, filtros) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref.read(ventasApiProvider).fetchClientes(filtros);
    });

final ventasRiesgoClientesProvider = FutureProvider.autoDispose
    .family<VentasRiesgoClientes, VentasFiltros>((ref, filtros) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref.read(ventasApiProvider).fetchRiesgoClientes(filtros);
    });

final ventasMatrizProvider = FutureProvider.autoDispose
    .family<VentasMatriz, VentasFiltros>((ref, filtros) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref.read(ventasApiProvider).fetchMatrizClientes(filtros);
    });

final ventasProductosProvider = FutureProvider.autoDispose
    .family<VentasMatrizProductos, VentasFiltros>((ref, filtros) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref.read(ventasApiProvider).fetchMatrizProductos(filtros);
    });

final ventasRendimientoProductosProvider = FutureProvider.autoDispose
    .family<VentasRendimientoProductos, VentasFiltros>((ref, filtros) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref.read(ventasApiProvider).fetchRendimientoProductos(filtros);
    });

final ventasSucursalesProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
  return ref.read(ventasApiProvider).fetchSucursales();
});

final ventasProyeccionProvider = FutureProvider.autoDispose
    .family<VentasProyeccion, VentasProyeccionRequest>((ref, request) async {
      await requireVentasRead(ref.watch(ventasCrudPermissionProvider.future));
      return ref
          .read(ventasApiProvider)
          .fetchProyeccion(
            anioObjetivo: request.anioObjetivo,
            suc: request.suc,
            conservador: request.conservador,
            base: request.base,
            optimista: request.optimista,
          );
    });

class VentasProyeccionRequest {
  const VentasProyeccionRequest({
    required this.anioObjetivo,
    this.suc = '',
    this.conservador = 0.05,
    this.base = 0.10,
    this.optimista = 0.15,
  });
  final int anioObjetivo;
  final String suc;
  final double conservador;
  final double base;
  final double optimista;
  @override
  bool operator ==(Object other) =>
      other is VentasProyeccionRequest &&
      other.anioObjetivo == anioObjetivo &&
      other.suc == suc &&
      other.conservador == conservador &&
      other.base == base &&
      other.optimista == optimista;
  @override
  int get hashCode =>
      Object.hash(anioObjetivo, suc, conservador, base, optimista);
}
