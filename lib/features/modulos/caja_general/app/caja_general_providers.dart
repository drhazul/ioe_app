import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/features/masterdata/access/access_models.dart';
import 'package:ioe_app/features/masterdata/access/access_providers.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';

import 'caja_general_api.dart';
import 'caja_general_models.dart';

final cajaGeneralApiProvider = Provider<CajaGeneralApi>(
  (ref) => CajaGeneralApi(ref.read(dioProvider)),
);

const cajaGeneralCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'PV_ENTREGA_CG',
  backendCode: 'caja-general',
);

final cajaGeneralPermisosProvider = effectiveFrontCrudPermissionProvider(
  cajaGeneralCrudQuery,
);

final cajaGeneralOperadoresProvider =
    FutureProvider.autoDispose<List<OperadorCaja>>((ref) async {
      final permissions = await ref.watch(cajaGeneralPermisosProvider.future);
      if (!permissions.canRead) {
        throw StateError('No tienes permiso de lectura para Caja General.');
      }
      return ref.read(cajaGeneralApiProvider).fetchOperadores();
    });

final cajaGeneralSucursalesProvider =
    FutureProvider.autoDispose<List<SucursalModel>>((ref) async {
      final permissions = await ref.watch(cajaGeneralPermisosProvider.future);
      if (!permissions.canRead) {
        throw StateError('No tienes permiso de lectura para Caja General.');
      }
      return ref.read(cajaGeneralApiProvider).fetchSucursalesAutorizadas();
    });

final cajaGeneralSucursalAutorizadaProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, suc) async {
      final code = suc.trim().toUpperCase();
      if (code.isEmpty || code == '000') return false;
      final permissions = await ref.watch(cajaGeneralPermisosProvider.future);
      if (!permissions.canRead) return false;
      final branches = await ref.watch(cajaGeneralSucursalesProvider.future);
      return branches.any((branch) => branch.suc.trim().toUpperCase() == code);
    });

final cajaGeneralJefeContabilidadProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  final token = await ref.read(storageProvider).getAccessToken();
  if (token == null || token.isEmpty) {
    throw StateError('No se pudo resolver el usuario de Caja General.');
  }
  final payload = _decodeCajaGeneralToken(token);
  final username = (payload['username'] ?? payload['USERNAME'] ?? '')
      .toString()
      .trim()
      .toUpperCase();
  final tokenRole = _cajaGeneralRoleText(payload);
  if (_isJefeContabilidadRole(tokenRole)) return true;
  if (username.isEmpty) {
    throw StateError('No se pudo resolver el rol de Caja General.');
  }

  final users = await ref.watch(cajaGeneralOperadoresProvider.future);
  for (final user in users) {
    if (user.username.trim().toUpperCase() != username) continue;
    final userRole = '${user.rolCodigo ?? ''} ${user.rolNombre ?? ''}';
    return _isJefeContabilidadRole(userRole);
  }
  throw StateError('No se pudo resolver el rol de Caja General.');
});

enum CajaGeneralCrudAction { read, create, update }

bool cajaGeneralHasPermission(
  EffectiveFrontCrudPermission permissions,
  CajaGeneralCrudAction action,
) => switch (action) {
  CajaGeneralCrudAction.read => permissions.canRead,
  CajaGeneralCrudAction.create => permissions.canCreate,
  CajaGeneralCrudAction.update => permissions.canUpdate,
};

Future<bool> cajaGeneralOperationAuthorized({
  required WidgetRef ref,
  required String suc,
  required CajaGeneralCrudAction action,
}) async {
  try {
    final permissions = await ref.read(cajaGeneralPermisosProvider.future);
    if (!cajaGeneralHasPermission(permissions, action)) return false;
    return await ref.read(cajaGeneralSucursalAutorizadaProvider(suc).future);
  } catch (_) {
    return false;
  }
}

Map<String, dynamic> _decodeCajaGeneralToken(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return {};
    final payload = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    return Map<String, dynamic>.from(json.decode(payload) as Map);
  } catch (_) {
    return {};
  }
}

String _cajaGeneralRoleText(Map<String, dynamic> payload) =>
    '${payload['roleCode'] ?? payload['ROLECODE'] ?? payload['rolCodigo'] ?? payload['ROLCODIGO'] ?? ''} '
    '${payload['roleName'] ?? payload['ROLENAME'] ?? payload['rolNombre'] ?? payload['ROLNOMBRE'] ?? payload['role'] ?? payload['ROLE'] ?? ''}';

bool _isJefeContabilidadRole(String rawRole) {
  final role = rawRole.trim().toUpperCase();
  return role.contains('JEFE DE CONTABIL') ||
      role.contains('JEFE CONTABIL') ||
      role.contains('JEFECONTABIL') ||
      role.contains('JEF_CONTA') ||
      role.contains('JEFCONTA');
}

final cajaGeneralFiltrosProvider = StateProvider<CajaGeneralFiltros>((ref) {
  final now = DateTime.now();
  return CajaGeneralFiltros(
    suc: '',
    fecha: DateTime(now.year, now.month, now.day),
    opv: '',
    tipo: 'GLOBAL',
  );
});

final cajaGeneralEntregaOpvProvider = FutureProvider.autoDispose
    .family<CajaGeneralOpvResumen, CajaGeneralFiltros>((ref, filtros) async {
      final permissions = await ref.watch(cajaGeneralPermisosProvider.future);
      if (!permissions.canRead ||
          !permissions.canCreate ||
          !permissions.canUpdate) {
        throw StateError('El resumen OPV requiere permisos R, C y U.');
      }
      final permitted = await ref.watch(
        cajaGeneralSucursalAutorizadaProvider(filtros.suc).future,
      );
      if (!permitted) {
        throw StateError('Sucursal no autorizada para Caja General.');
      }
      final api = ref.read(cajaGeneralApiProvider);
      return api.fetchResumenOpv(
        suc: filtros.suc,
        fecha: filtros.fecha,
        opv: filtros.opv,
        tipo: filtros.tipo,
      );
    });

final cajaGeneralResumenGlobalProvider = FutureProvider.autoDispose
    .family<CajaGeneralGlobalResumen, CajaGeneralFiltros>((ref, filtros) async {
      final permitted = await ref.watch(
        cajaGeneralSucursalAutorizadaProvider(filtros.suc).future,
      );
      if (!permitted) {
        throw StateError('Sucursal no autorizada para Caja General.');
      }
      final api = ref.read(cajaGeneralApiProvider);
      return api.fetchResumenGlobal(
        suc: filtros.suc,
        fecha: filtros.fecha,
        tipo: filtros.tipo,
      );
    });

final cajaGeneralAccionesProvider = Provider<CajaGeneralApi>(
  (ref) => ref.read(cajaGeneralApiProvider),
);
