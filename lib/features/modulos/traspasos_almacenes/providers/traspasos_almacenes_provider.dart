import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/dio_provider.dart';
import '../data/traspasos_almacenes_api.dart';
import '../domain/traspaso_almacen_models.dart';

class TraspasosAlmacenesQuery {
  const TraspasosAlmacenesQuery({
    required this.tipo,
    this.page = 1,
    this.limit = 30,
    this.doc = '',
    this.usuario = '',
    this.estatus = '',
    this.fecha = '',
    this.sucursal = '',
  });

  final String tipo;
  final int page;
  final int limit;
  final String doc;
  final String usuario;
  final String estatus;
  final String fecha;
  final String sucursal;

  @override
  bool operator ==(Object other) =>
      other is TraspasosAlmacenesQuery &&
      other.tipo == tipo &&
      other.page == page &&
      other.limit == limit &&
      other.doc == doc &&
      other.usuario == usuario &&
      other.estatus == estatus &&
      other.fecha == fecha &&
      other.sucursal == sucursal;

  @override
  int get hashCode =>
      Object.hash(tipo, page, limit, doc, usuario, estatus, fecha, sucursal);
}

final traspasosAlmacenesApiProvider = Provider<TraspasosAlmacenesApi>(
  (ref) => TraspasosAlmacenesApi(ref.read(dioProvider)),
);

final traspasosAlmacenesProvider = FutureProvider.autoDispose
    .family<TraspasoAlmacenPageResult, TraspasosAlmacenesQuery>((ref, query) {
      return ref
          .read(traspasosAlmacenesApiProvider)
          .fetch(
            tipo: query.tipo,
            page: query.page,
            limit: query.limit,
            doc: query.doc,
            usuario: query.usuario,
            estatus: query.estatus,
            fecha: query.fecha,
            sucursal: query.sucursal,
          );
    });
