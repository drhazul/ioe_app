import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';
import 'package:ioe_app/core/auth/auth_controller.dart';

import 'users_api.dart';
import 'users_models.dart';
import '../access/access_models.dart';
import '../access/access_providers.dart';

const usersCrudQuery = EffectiveFrontCrudQuery(
  frontCode: 'USUARIOS',
  backendCode: 'users',
);
final usersCrudPermissionProvider = effectiveFrontCrudPermissionProvider(
  usersCrudQuery,
);

final usersApiProvider = Provider<UsersApi>(
  (ref) => UsersApi(ref.read(dioProvider)),
);

final usersAdminCapabilityProvider = FutureProvider.autoDispose<bool>((ref) {
  final identity = ref.watch(
    authControllerProvider.select(
      (a) => (a.isAuthenticated, a.userId, a.username, a.roleId, a.suc),
    ),
  );
  if (!identity.$1) return false;
  return ref.read(usersApiProvider).canAdministerUsers();
});

final administrativeUsersListProvider =
    FutureProvider.autoDispose<List<UserModel>>((ref) async {
      final permission = await ref.watch(usersCrudPermissionProvider.future);
      if (!permission.canRead) {
        throw StateError('Sin permiso de lectura para usuarios.');
      }
      return ref.read(usersApiProvider).fetchAdministrativeUsers();
    });

final userProvider = FutureProvider.autoDispose.family<UserModel, int>((
  ref,
  id,
) async {
  final permission = await ref.watch(usersCrudPermissionProvider.future);
  if (!permission.canRead) {
    throw StateError('Sin permiso de lectura para usuarios.');
  }
  return ref.read(usersApiProvider).fetchUser(id);
});
