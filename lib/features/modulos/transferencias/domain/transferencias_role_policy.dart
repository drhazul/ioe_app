import '../../../../core/auth/auth_state.dart';

bool isComprasReabastoTransferenciasUser(AuthState auth) {
  final username = (auth.username ?? '').trim().toUpperCase();
  final roleCode = (auth.roleCode ?? '').trim().toUpperCase();
  final roleName = (auth.roleName ?? '').trim().toUpperCase();
  return username == 'JEFCOM' &&
      (roleCode == 'JEFDECOMYREA' ||
          (roleName.contains('JEFE') &&
              roleName.contains('COMPRAS') &&
              roleName.contains('REABASTO')));
}

bool isTransferenciasInventoryChief(AuthState auth) {
  if (auth.roleId == 2) return true;
  final roleCode = (auth.roleCode ?? '').trim().toUpperCase();
  return roleCode == 'INVJEF' ||
      roleCode == 'JEFE_INVENTARIOS' ||
      isComprasReabastoTransferenciasUser(auth);
}
