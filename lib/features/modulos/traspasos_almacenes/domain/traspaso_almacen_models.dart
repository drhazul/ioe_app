class TraspasoAlmacenSucursal {
  const TraspasoAlmacenSucursal({required this.suc, required this.nombre});

  final String suc;
  final String nombre;

  factory TraspasoAlmacenSucursal.fromJson(Map<String, dynamic> json) =>
      TraspasoAlmacenSucursal(
        suc: _text(json['suc']),
        nombre: _text(json['nombre']),
      );
}

class TraspasoAlmacenPageResult {
  const TraspasoAlmacenPageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
  });

  final List<TraspasoAlmacen> items;
  final int total;
  final int page;
  final int limit;
}

class TraspasoHistorialPageResult {
  const TraspasoHistorialPageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
  });

  final List<TraspasoHistorialItem> items;
  final int total;
  final int page;
  final int limit;
}

class TraspasoHistorialItem {
  const TraspasoHistorialItem({
    required this.id,
    required this.fecha,
    required this.almacen,
    required this.descripcion,
  });

  final int id;
  final DateTime? fecha;
  final String almacen;
  final String descripcion;

  factory TraspasoHistorialItem.fromJson(Map<String, dynamic> json) {
    final rawDate = json['FCND'] ?? json['fcnd'];
    return TraspasoHistorialItem(
      id: int.tryParse('${json['ID'] ?? json['id']}') ?? 0,
      fecha: rawDate == null ? null : DateTime.tryParse(rawDate.toString()),
      almacen: _text(json['ALMACEN'] ?? json['almacen']),
      descripcion: _text(json['DESCRIPCION'] ?? json['descripcion']),
    );
  }
}

class TraspasoAlmacen {
  const TraspasoAlmacen({
    required this.doc,
    required this.usuario,
    required this.estatus,
    required this.almacenSalida,
    required this.almacenEntrada,
    this.sucursalSalida = '',
    this.sucursalEntrada = '',
    required this.cantidad,
    required this.importe,
    this.fecha,
    this.documentoEntradaFuente = '',
    this.documentoSalidaFuente = '',
    this.colaboradorRecibio = '',
    this.articulosConfirmados = true,
  });

  final String doc;
  final String usuario;
  final String estatus;
  final String almacenSalida;
  final String almacenEntrada;
  final String sucursalSalida;
  final String sucursalEntrada;
  final double cantidad;
  final double importe;
  final DateTime? fecha;
  final String documentoEntradaFuente;
  final String documentoSalidaFuente;
  final String colaboradorRecibio;
  final bool articulosConfirmados;

  bool get tieneDocumentoFuente =>
      documentoEntradaFuente.isNotEmpty || documentoSalidaFuente.isNotEmpty;

  factory TraspasoAlmacen.fromJson(Map<String, dynamic> json) {
    final rawDate = json['FCND'] ?? json['fcnd'];
    return TraspasoAlmacen(
      doc: _text(json['DOC'] ?? json['doc']),
      usuario: _text(json['USR'] ?? json['usr']),
      estatus: _text(json['ESTATUS'] ?? json['estatus']).toUpperCase(),
      almacenSalida: _text(json['ALM_SAL'] ?? json['almSal']),
      almacenEntrada: _text(json['ALM_ENT'] ?? json['almEnt']),
      sucursalSalida: _text(json['SUC_SAL'] ?? json['sucSal']),
      sucursalEntrada: _text(json['SUC_ENT'] ?? json['sucEnt']),
      cantidad: _number(json['CTD'] ?? json['ctd']),
      importe: _number(json['IMP'] ?? json['imp']),
      fecha: rawDate == null ? null : DateTime.tryParse(rawDate.toString()),
      documentoEntradaFuente: _text(json['DOC_ENT'] ?? json['docEnt']),
      documentoSalidaFuente: _text(json['DOC_SAL'] ?? json['docSal']),
      colaboradorRecibio: _text(
        json['COLABORADOR_RECIBIO'] ??
            json['colaboradorRecibio'] ??
            json['COLAB'],
      ),
      articulosConfirmados: _bool(
        json['CONF_ART'] ?? json['confArt'],
        fallback: true,
      ),
    );
  }
}

class TraspasoAlmacenArticulo {
  const TraspasoAlmacenArticulo({
    required this.id,
    required this.documento,
    required this.articulo,
    required this.cantidad,
    required this.descripcion,
    required this.laboratorio,
    required this.estatus,
    required this.existenciaTotal,
    required this.existenciaOrigen,
    required this.existenciaDestino,
    required this.costo,
    required this.importe,
    this.seleccionado = true,
    this.colaboradorId = '',
    this.colaboradorRecibio = '',
  });

  final int id;
  final String documento;
  final String articulo;
  final double cantidad;
  final String descripcion;
  final String laboratorio;
  final String estatus;
  final double existenciaTotal;
  final double existenciaOrigen;
  final double existenciaDestino;
  final double costo;
  // Importe extendido (cantidad por costo), usado para el total del documento.
  final double importe;
  final bool seleccionado;
  final String colaboradorId;
  final String colaboradorRecibio;

  factory TraspasoAlmacenArticulo.fromJson(Map<String, dynamic> json) =>
      TraspasoAlmacenArticulo(
        id: int.tryParse('${json['IDPD'] ?? json['idpd']}') ?? 0,
        documento: _text(json['DOC'] ?? json['doc']),
        articulo: _text(json['ART'] ?? json['art']),
        cantidad: _number(json['CTD'] ?? json['ctd']),
        descripcion: _text(json['DESC'] ?? json['desc']),
        laboratorio: _text(json['LABORATORIO'] ?? json['laboratorio']),
        estatus: _text(json['ESTATUS'] ?? json['estatus']),
        existenciaTotal: _number(
          json['EXIST_ORIG'] ?? json['EXIST_T'] ?? json['exist_t'],
        ),
        existenciaOrigen: _number(
          json['EXIST_ORIG'] ?? json['EXIST_T'] ?? json['exist_t'],
        ),
        existenciaDestino: _number(json['EXIST_DEST'] ?? json['exist_dest']),
        costo: _number(json['IMP'] ?? json['imp']),
        importe: _number(json['TOTAL'] ?? json['total']),
        seleccionado: _bool(
          json['INCLUIDO'] ?? json['incluido'],
          fallback: true,
        ),
        colaboradorId: _text(json['COLAB_ID'] ?? json['colaboradorId']),
        colaboradorRecibio: _text(
          json['COLABORADOR_RECIBIO'] ??
              json['COLAB'] ??
              json['colaboradorRecibio'],
        ),
      );
}

class TraspasoArticuloFuente {
  const TraspasoArticuloFuente({
    required this.articulo,
    required this.descripcion,
    required this.cantidad,
  });

  final String articulo;
  final String descripcion;
  final double cantidad;

  factory TraspasoArticuloFuente.fromJson(Map<String, dynamic> json) =>
      TraspasoArticuloFuente(
        articulo: _text(json['art'] ?? json['ART']),
        descripcion: _text(json['descripcion'] ?? json['DES']),
        cantidad: _number(json['cantidad'] ?? json['CTD']),
      );
}

String _text(dynamic value) => (value ?? '').toString().trim();

double _number(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse((value ?? '').toString()) ?? 0;

bool _bool(dynamic value, {required bool fallback}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  return const {'1', 'true', 'yes'}.contains(value.toString().toLowerCase());
}
