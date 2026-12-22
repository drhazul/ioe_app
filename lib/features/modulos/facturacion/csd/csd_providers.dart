import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'csd_api.dart';
import 'csd_models.dart';

final csdApiProvider = Provider<CsdApi>((ref) => CsdApi(ref.read(dioProvider)));

final csdCapabilitiesProvider = FutureProvider.autoDispose<CsdCapabilities>((
  ref,
) async {
  return ref.read(csdApiProvider).capacidades();
});

final csdListProvider = FutureProvider.autoDispose<List<CsdModel>>((ref) async {
  return ref.read(csdApiProvider).listar();
});

String csdEstadosFolioKey(Iterable<String> idFols) {
  final normalizados = <String, String>{};
  for (final idFol in idFols) {
    final limpio = idFol.trim();
    if (limpio.isNotEmpty && limpio != '-') {
      normalizados.putIfAbsent(limpio.toUpperCase(), () => limpio);
    }
  }
  return jsonEncode(normalizados.values.toList());
}

final csdEstadosPorFolioProvider = FutureProvider.autoDispose
    .family<Map<String, CsdFolioEstado>, String>((ref, foliosJson) async {
      final decoded = jsonDecode(foliosJson);
      if (decoded is! List) return const {};
      final idFols = decoded.whereType<String>().toList();
      if (idFols.isEmpty) return const {};
      return ref.read(csdApiProvider).estadosPorFolios(idFols);
    });
