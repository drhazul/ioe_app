import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ioe_app/core/dio_provider.dart';

import 'jrq_api.dart';
import 'jrq_models.dart';

class JrqCache {
  final Map<String, List<JrqDepaModel>> depa = {};
  final Map<(String, double), List<JrqSubdModel>> subd = {};
  final Map<(String, double), List<JrqClasModel>> clas = {};
  final Map<(String, double), List<JrqSclaModel>> scla = {};
  final Map<(String, double), List<JrqScla2Model>> scla2 = {};
  final Map<(String, double), List<JrqGuiaModel>> guia = {};

  void clear() {
    depa.clear();
    subd.clear();
    clas.clear();
    scla.clear();
    scla2.clear();
    guia.clear();
  }
}

final jrqCacheProvider = Provider<JrqCache>((ref) => JrqCache());

final jrqDepaListProvider = FutureProvider.autoDispose
    .family<List<JrqDepaModel>, String>((ref, front) async {
  final cache = ref.read(jrqCacheProvider);
  final cached = cache.depa[front];
  if (cached != null) return cached;
  final items = await JrqApi(ref.read(dioProvider), front: front).fetchDepa();
  cache.depa[front] = items;
  return items;
});

final jrqSubdListProvider = FutureProvider.autoDispose
    .family<List<JrqSubdModel>, (String, double?)>((ref, args) async {
  final parent = args.$2;
  if (parent == null) return [];
  final key = (args.$1, parent);
  final cache = ref.read(jrqCacheProvider);
  final cached = cache.subd[key];
  if (cached != null) return cached;
  final items = await JrqApi(ref.read(dioProvider), front: args.$1)
      .fetchSubd(depa: parent);
  cache.subd[key] = items;
  return items;
});

final jrqClasListProvider = FutureProvider.autoDispose
    .family<List<JrqClasModel>, (String, double?)>((ref, args) async {
  final parent = args.$2;
  if (parent == null) return [];
  final key = (args.$1, parent);
  final cache = ref.read(jrqCacheProvider);
  final cached = cache.clas[key];
  if (cached != null) return cached;
  final items = await JrqApi(ref.read(dioProvider), front: args.$1)
      .fetchClas(subd: parent);
  cache.clas[key] = items;
  return items;
});

final jrqSclaListProvider = FutureProvider.autoDispose
    .family<List<JrqSclaModel>, (String, double?)>((ref, args) async {
  final parent = args.$2;
  if (parent == null) return [];
  final key = (args.$1, parent);
  final cache = ref.read(jrqCacheProvider);
  final cached = cache.scla[key];
  if (cached != null) return cached;
  final items = await JrqApi(ref.read(dioProvider), front: args.$1)
      .fetchScla(clas: parent);
  cache.scla[key] = items;
  return items;
});

final jrqScla2ListProvider = FutureProvider.autoDispose
    .family<List<JrqScla2Model>, (String, double?)>((ref, args) async {
  final parent = args.$2;
  if (parent == null) return [];
  final key = (args.$1, parent);
  final cache = ref.read(jrqCacheProvider);
  final cached = cache.scla2[key];
  if (cached != null) return cached;
  final items = await JrqApi(ref.read(dioProvider), front: args.$1)
      .fetchScla2(scla: parent);
  cache.scla2[key] = items;
  return items;
});

final jrqGuiaListProvider = FutureProvider.autoDispose
    .family<List<JrqGuiaModel>, (String, double?)>((ref, args) async {
  final parent = args.$2;
  if (parent == null) return [];
  final key = (args.$1, parent);
  final cache = ref.read(jrqCacheProvider);
  final cached = cache.guia[key];
  if (cached != null) return cached;
  final items = await JrqApi(ref.read(dioProvider), front: args.$1)
      .fetchGuia(scla2: parent);
  cache.guia[key] = items;
  return items;
});
