import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../masterdata/access/access_models.dart';
import 'retiros_providers.dart';

Widget retiroAccessStatus(
  WidgetRef ref,
  AsyncValue<EffectiveFrontCrudPermission> permissions,
) {
  return Scaffold(
    appBar: AppBar(title: const Text('Retiro parcial')),
    body: Center(
      child: permissions.isLoading
          ? const CircularProgressIndicator()
          : permissions.hasError
          ? TextButton(
              onPressed: () => ref.invalidate(retirosCrudProvider),
              child: const Text('Reintentar consulta de permisos'),
            )
          : const Text('Sin permiso de lectura de retiros'),
    ),
  );
}
