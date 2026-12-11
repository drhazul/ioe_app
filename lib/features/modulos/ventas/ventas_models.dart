class VentasFiltros {
  const VentasFiltros({
    required this.desde,
    required this.hasta,
    this.suc = '',
    this.cliente = '',
    this.producto = '',
    this.clienteId = '',
    this.productoId = '',
    this.vista = 'monto',
    this.granularidad = 'ANUAL',
    this.compararAnios = '',
    this.periodos = '',
    this.excluirMeses = '',
  });

  final DateTime desde;
  final DateTime hasta;
  final String suc;
  final String cliente;
  final String producto;
  final String clienteId;
  final String productoId;
  final String vista;
  final String granularidad;
  final String compararAnios;
  final String periodos;
  final String excluirMeses;

  VentasFiltros copyWith({
    DateTime? desde,
    DateTime? hasta,
    String? suc,
    String? cliente,
    String? producto,
    String? clienteId,
    String? productoId,
    String? vista,
    String? granularidad,
    String? compararAnios,
    String? periodos,
    String? excluirMeses,
  }) {
    return VentasFiltros(
      desde: desde ?? this.desde,
      hasta: hasta ?? this.hasta,
      suc: suc ?? this.suc,
      cliente: cliente ?? this.cliente,
      producto: producto ?? this.producto,
      clienteId: clienteId ?? this.clienteId,
      productoId: productoId ?? this.productoId,
      vista: vista ?? this.vista,
      granularidad: granularidad ?? this.granularidad,
      compararAnios: compararAnios ?? this.compararAnios,
      periodos: periodos ?? this.periodos,
      excluirMeses: excluirMeses ?? this.excluirMeses,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is VentasFiltros &&
        other.desde == desde &&
        other.hasta == hasta &&
        other.suc == suc &&
        other.cliente == cliente &&
        other.producto == producto &&
        other.clienteId == clienteId &&
        other.productoId == productoId &&
        other.vista == vista &&
        other.granularidad == granularidad &&
        other.compararAnios == compararAnios &&
        other.periodos == periodos &&
        other.excluirMeses == excluirMeses;
  }

  @override
  int get hashCode => Object.hash(
    desde,
    hasta,
    suc,
    cliente,
    producto,
    clienteId,
    productoId,
    vista,
    granularidad,
    compararAnios,
    periodos,
    excluirMeses,
  );
}

class VentasRiesgoResumen {
  const VentasRiesgoResumen({
    required this.total,
    required this.criticos,
    required this.altos,
    required this.medios,
    required this.crecimiento,
    required this.ventaEnRiesgo,
    required this.clientesSinCompra,
  });

  final int total;
  final int criticos;
  final int altos;
  final int medios;
  final int crecimiento;
  final double ventaEnRiesgo;
  final int clientesSinCompra;

  factory VentasRiesgoResumen.fromJson(Map<String, dynamic> json) =>
      VentasRiesgoResumen(
        total: _riskInt(json['total']),
        criticos: _riskInt(json['criticos']),
        altos: _riskInt(json['altos']),
        medios: _riskInt(json['medios']),
        crecimiento: _riskInt(json['crecimiento']),
        ventaEnRiesgo: _riskNumber(json['ventaEnRiesgo']),
        clientesSinCompra: _riskInt(json['clientesSinCompra']),
      );
}

class VentasRiesgoCliente {
  const VentasRiesgoCliente({
    required this.idc,
    required this.cliente,
    required this.suc,
    required this.actual,
    required this.anterior,
    required this.anioAnterior,
    required this.variacion,
    required this.perdida,
    required this.ultimaCompra,
    required this.diasSinCompra,
    required this.tickets,
    required this.nivel,
    required this.score,
    required this.motivo,
    required this.serie,
  });

  final String? idc;
  final String cliente;
  final String? suc;
  final double actual;
  final double anterior;
  final double anioAnterior;
  final double variacion;
  final double perdida;
  final String? ultimaCompra;
  final int? diasSinCompra;
  final double tickets;
  final String nivel;
  final int score;
  final String motivo;
  final List<double> serie;

  factory VentasRiesgoCliente.fromJson(Map<String, dynamic> json) =>
      VentasRiesgoCliente(
        idc: json['idc']?.toString(),
        cliente: json['cliente']?.toString() ?? 'Sin nombre',
        suc: json['suc']?.toString(),
        actual: _riskNumber(json['actual']),
        anterior: _riskNumber(json['anterior']),
        anioAnterior: _riskNumber(json['anioAnterior']),
        variacion: _riskNumber(json['variacion']),
        perdida: _riskNumber(json['perdida']),
        ultimaCompra: json['ultimaCompra']?.toString(),
        diasSinCompra: json['diasSinCompra'] == null
            ? null
            : _riskInt(json['diasSinCompra']),
        tickets: _riskNumber(json['tickets']),
        nivel: json['nivel']?.toString() ?? 'ESTABLE',
        score: _riskInt(json['score']),
        motivo: json['motivo']?.toString() ?? '',
        serie: ((json['serie'] as List?) ?? const [])
            .map(_riskNumber)
            .toList(growable: false),
      );
}

class VentasRiesgoClientes {
  const VentasRiesgoClientes({
    required this.desde,
    required this.hasta,
    required this.comparacionDesde,
    required this.comparacionHasta,
    required this.suc,
    required this.resumen,
    required this.clientes,
  });

  final String desde;
  final String hasta;
  final String comparacionDesde;
  final String comparacionHasta;
  final String? suc;
  final VentasRiesgoResumen resumen;
  final List<VentasRiesgoCliente> clientes;

  factory VentasRiesgoClientes.fromJson(Map<String, dynamic> json) {
    final filtros = Map<String, dynamic>.from(
      (json['filtros'] as Map?) ?? const {},
    );
    final comparacion = Map<String, dynamic>.from(
      (json['comparacion'] as Map?) ?? const {},
    );
    final rows = (json['clientes'] as List?) ?? const [];
    return VentasRiesgoClientes(
      desde: filtros['desde']?.toString() ?? '',
      hasta: filtros['hasta']?.toString() ?? '',
      comparacionDesde: comparacion['desde']?.toString() ?? '',
      comparacionHasta: comparacion['hasta']?.toString() ?? '',
      suc: filtros['suc']?.toString(),
      resumen: VentasRiesgoResumen.fromJson(
        Map<String, dynamic>.from((json['summary'] as Map?) ?? const {}),
      ),
      clientes: rows
          .whereType<Map>()
          .map(
            (e) => VentasRiesgoCliente.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
    );
  }
}

double _riskNumber(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;
int _riskInt(Object? value) => _riskNumber(value).round();

class VentasClienteOpcion {
  const VentasClienteOpcion({required this.idc, required this.cliente});
  final String idc;
  final String cliente;
  factory VentasClienteOpcion.fromJson(Map<String, dynamic> json) =>
      VentasClienteOpcion(
        idc: json['idc']?.toString() ?? '',
        cliente: json['cliente']?.toString() ?? 'Sin nombre',
      );
  @override
  String toString() => '$cliente (${idc.isEmpty ? 'sin ID' : idc})';
}

class VentasProductoOpcion {
  const VentasProductoOpcion({
    required this.art,
    required this.upc,
    required this.descripcion,
    required this.valorExacto,
  });
  final String? art;
  final String? upc;
  final String descripcion;
  final String valorExacto;
  factory VentasProductoOpcion.fromJson(Map<String, dynamic> json) =>
      VentasProductoOpcion(
        art: json['art']?.toString(),
        upc: json['upc']?.toString(),
        descripcion: json['descripcion']?.toString() ?? 'Sin descripción',
        valorExacto: json['valorExacto']?.toString() ?? '',
      );
  String get titulo => '${art ?? upc ?? ''} · $descripcion'.trim().replaceFirst(
    RegExp(r'^· '),
    '',
  );
  @override
  String toString() => titulo;
}

class VentasResumen {
  const VentasResumen({
    required this.ventaBruta,
    required this.devoluciones,
    required this.ventaNeta,
    required this.tickets,
    required this.clientes,
    required this.unidades,
    required this.ticketPromedio,
    required this.productos,
    required this.sucursales,
    required this.clientesMes,
    required this.comparativa,
    required this.tendenciaGranularidad,
    required this.tendencia,
  });

  final double ventaBruta;
  final double devoluciones;
  final double ventaNeta;
  final int tickets;
  final int clientes;
  final double unidades;
  final double ticketPromedio;
  final List<VentasProducto> productos;
  final List<VentasSucursal> sucursales;
  final List<VentasClienteMes> clientesMes;
  final VentasComparativa comparativa;
  final String tendenciaGranularidad;
  final List<VentasTendencia> tendencia;

  factory VentasResumen.fromJson(Map<String, dynamic> json) {
    final resumen = Map<String, dynamic>.from(
      (json['resumen'] as Map?) ?? const <String, dynamic>{},
    );
    final productos = (json['productos'] as List?) ?? const [];
    final sucursales = (json['sucursales'] as List?) ?? const [];
    final clientes = (json['clientes'] as List?) ?? const [];
    final comparativa = Map<String, dynamic>.from(
      (json['comparativa'] as Map?) ?? const <String, dynamic>{},
    );
    final tendencia = (json['tendencia'] as List?) ?? const [];
    return VentasResumen(
      ventaBruta: _number(resumen['ventaBruta']),
      devoluciones: _number(resumen['devoluciones']),
      ventaNeta: _number(resumen['ventaNeta']),
      tickets: _number(resumen['tickets']).round(),
      clientes: _number(resumen['clientes']).round(),
      unidades: _number(resumen['unidades']),
      ticketPromedio: _number(resumen['ticketPromedio']),
      productos: productos
          .whereType<Map>()
          .map((e) => VentasProducto.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      sucursales: sucursales
          .whereType<Map>()
          .map((e) => VentasSucursal.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      clientesMes: clientes
          .whereType<Map>()
          .map((e) => VentasClienteMes.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      comparativa: VentasComparativa.fromJson(comparativa),
      tendenciaGranularidad: (json['tendenciaGranularidad'] ?? 'DIARIO')
          .toString(),
      tendencia: tendencia
          .whereType<Map>()
          .map((e) => VentasTendencia.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
    );
  }

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class VentasComparativa {
  const VentasComparativa({
    required this.periodoAnteriorDesde,
    required this.periodoAnteriorHasta,
    required this.ventaNetaAnterior,
    required this.ticketsAnteriores,
    required this.crecimientoPorcentual,
  });

  final String periodoAnteriorDesde;
  final String periodoAnteriorHasta;
  final double ventaNetaAnterior;
  final int ticketsAnteriores;
  final double? crecimientoPorcentual;

  factory VentasComparativa.fromJson(Map<String, dynamic> json) {
    final anterior = Map<String, dynamic>.from(
      (json['periodoAnterior'] as Map?) ?? const <String, dynamic>{},
    );
    final growth = json['crecimientoPorcentual'];
    return VentasComparativa(
      periodoAnteriorDesde: anterior['desde']?.toString() ?? '',
      periodoAnteriorHasta: anterior['hasta']?.toString() ?? '',
      ventaNetaAnterior: VentasResumen._number(anterior['ventaNeta']),
      ticketsAnteriores: VentasResumen._number(anterior['tickets']).round(),
      crecimientoPorcentual: growth == null
          ? null
          : VentasResumen._number(growth),
    );
  }
}

class VentasTendencia {
  const VentasTendencia({
    required this.fecha,
    required this.ventaNeta,
    required this.tickets,
  });

  final String fecha;
  final double ventaNeta;
  final int tickets;

  factory VentasTendencia.fromJson(Map<String, dynamic> json) {
    return VentasTendencia(
      fecha: json['fecha']?.toString() ?? '',
      ventaNeta: VentasResumen._number(json['ventaNeta']),
      tickets: VentasResumen._number(json['tickets']).round(),
    );
  }
}

class VentasClienteMes {
  const VentasClienteMes({
    required this.idc,
    required this.cliente,
    required this.suc,
    required this.anio,
    required this.mes,
    required this.ventaNeta,
    required this.tickets,
  });

  final String? idc;
  final String cliente;
  final String? suc;
  final int anio;
  final int mes;
  final double ventaNeta;
  final int tickets;

  factory VentasClienteMes.fromJson(Map<String, dynamic> json) {
    return VentasClienteMes(
      idc: json['idc']?.toString(),
      cliente: json['cliente']?.toString() ?? 'Sin nombre',
      suc: json['suc']?.toString(),
      anio: VentasResumen._number(json['anio']).round(),
      mes: VentasResumen._number(json['mes']).round(),
      ventaNeta: VentasResumen._number(json['ventaNeta']),
      tickets: VentasResumen._number(json['tickets']).round(),
    );
  }
}

class VentasMatriz {
  const VentasMatriz({required this.columnas, required this.filas});

  final List<VentasMatrizColumna> columnas;
  final List<VentasMatrizFila> filas;

  factory VentasMatriz.fromJson(Map<String, dynamic> json) {
    final columns = (json['columnas'] as List?) ?? const [];
    final rows = (json['filas'] as List?) ?? const [];
    return VentasMatriz(
      columnas: columns
          .whereType<Map>()
          .map(
            (e) => VentasMatrizColumna.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      filas: rows
          .whereType<Map>()
          .map((e) => VentasMatrizFila.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
    );
  }
}

class VentasMatrizColumna {
  const VentasMatrizColumna({required this.key, required this.label});
  final String key;
  final String label;

  factory VentasMatrizColumna.fromJson(Map<String, dynamic> json) =>
      VentasMatrizColumna(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
      );
}

class VentasMatrizFila {
  const VentasMatrizFila({
    required this.idc,
    required this.cliente,
    required this.suc,
    required this.valores,
    required this.unidades,
    required this.total,
    required this.totalUnidades,
  });
  final String? idc;
  final String cliente;
  final String? suc;
  final Map<String, double> valores;
  final Map<String, double> unidades;
  final double total;
  final double totalUnidades;

  factory VentasMatrizFila.fromJson(Map<String, dynamic> json) {
    final raw = (json['valores'] as Map?) ?? const {};
    return VentasMatrizFila(
      idc: json['idc']?.toString(),
      cliente: json['cliente']?.toString() ?? 'Sin nombre',
      suc: json['suc']?.toString(),
      valores: raw.map(
        (key, value) => MapEntry(key.toString(), VentasResumen._number(value)),
      ),
      unidades: ((json['unidades'] as Map?) ?? const {}).map(
        (key, value) => MapEntry(key.toString(), VentasResumen._number(value)),
      ),
      total: VentasResumen._number(json['total']),
      totalUnidades: VentasResumen._number(json['totalUnidades']),
    );
  }
}

class VentasProductoMatriz {
  const VentasProductoMatriz({
    required this.art,
    required this.upc,
    required this.producto,
    required this.suc,
    required this.valores,
    required this.unidades,
    required this.totalVenta,
    required this.totalUnidades,
  });
  final String? art;
  final String? upc;
  final String producto;
  final String? suc;
  final Map<String, double> valores;
  final Map<String, double> unidades;
  final double totalVenta;
  final double totalUnidades;

  factory VentasProductoMatriz.fromJson(Map<String, dynamic> json) {
    final rawValues = (json['valores'] as Map?) ?? const {};
    final rawUnits = (json['unidades'] as Map?) ?? const {};
    return VentasProductoMatriz(
      art: json['art']?.toString(),
      upc: json['upc']?.toString(),
      producto: json['producto']?.toString() ?? 'Sin descripción',
      suc: json['suc']?.toString(),
      valores: rawValues.map(
        (key, value) => MapEntry(key.toString(), VentasResumen._number(value)),
      ),
      unidades: rawUnits.map(
        (key, value) => MapEntry(key.toString(), VentasResumen._number(value)),
      ),
      totalVenta: VentasResumen._number(json['totalVenta']),
      totalUnidades: VentasResumen._number(json['totalUnidades']),
    );
  }
}

class VentasMatrizProductos {
  const VentasMatrizProductos({required this.columnas, required this.filas});
  final List<VentasMatrizColumna> columnas;
  final List<VentasProductoMatriz> filas;

  factory VentasMatrizProductos.fromJson(Map<String, dynamic> json) {
    final columns = (json['columnas'] as List?) ?? const [];
    final rows = (json['filas'] as List?) ?? const [];
    return VentasMatrizProductos(
      columnas: columns
          .whereType<Map>()
          .map(
            (e) => VentasMatrizColumna.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      filas: rows
          .whereType<Map>()
          .map(
            (e) => VentasProductoMatriz.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
    );
  }
}

class VentasRendimientoProducto {
  const VentasRendimientoProducto({
    required this.art,
    required this.upc,
    required this.producto,
    required this.suc,
    required this.unidades,
    required this.ventaNeta,
    required this.costoTotal,
    required this.costoUnitario,
    required this.costoDisponible,
    required this.utilidad,
    required this.margen,
    required this.precioPromedio,
    required this.unidadesAnterior,
    required this.ventaAnterior,
    required this.utilidadAnterior,
    required this.variacionVenta,
    required this.variacionUtilidad,
    required this.estado,
  });

  final String? art;
  final String? upc;
  final String producto;
  final String? suc;
  final double unidades;
  final double ventaNeta;
  final double costoTotal;
  final double? costoUnitario;
  final bool costoDisponible;
  final double utilidad;
  final double margen;
  final double precioPromedio;
  final double unidadesAnterior;
  final double ventaAnterior;
  final double utilidadAnterior;
  final double variacionVenta;
  final double variacionUtilidad;
  final String estado;

  factory VentasRendimientoProducto.fromJson(Map<String, dynamic> json) =>
      VentasRendimientoProducto(
        art: json['art']?.toString(),
        upc: json['upc']?.toString(),
        producto: json['producto']?.toString() ?? 'Sin descripción',
        suc: json['suc']?.toString(),
        unidades: VentasResumen._number(json['unidades']),
        ventaNeta: VentasResumen._number(json['ventaNeta']),
        costoTotal: VentasResumen._number(json['costoTotal']),
        costoUnitario: json['costoUnitario'] == null
            ? null
            : VentasResumen._number(json['costoUnitario']),
        costoDisponible:
            json['costoDisponible'] == true || json['costoDisponible'] == 1,
        utilidad: VentasResumen._number(json['utilidad']),
        margen: VentasResumen._number(json['margen']),
        precioPromedio: VentasResumen._number(json['precioPromedio']),
        unidadesAnterior: VentasResumen._number(json['unidadesAnterior']),
        ventaAnterior: VentasResumen._number(json['ventaAnterior']),
        utilidadAnterior: VentasResumen._number(json['utilidadAnterior']),
        variacionVenta: VentasResumen._number(json['variacionVenta']),
        variacionUtilidad: VentasResumen._number(json['variacionUtilidad']),
        estado: json['estado']?.toString() ?? 'ESTABLE',
      );
}

class VentasRendimientoProductos {
  const VentasRendimientoProductos({
    required this.resumen,
    required this.filas,
  });
  final Map<String, double> resumen;
  final List<VentasRendimientoProducto> filas;

  factory VentasRendimientoProductos.fromJson(Map<String, dynamic> json) {
    final summary = Map<String, dynamic>.from(
      (json['resumen'] as Map?) ?? const {},
    );
    final rows = (json['filas'] as List?) ?? const [];
    return VentasRendimientoProductos(
      resumen: summary.map(
        (key, value) => MapEntry(key, VentasResumen._number(value)),
      ),
      filas: rows
          .whereType<Map>()
          .map(
            (e) => VentasRendimientoProducto.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(growable: false),
    );
  }
}

class VentasProducto {
  const VentasProducto({
    required this.art,
    required this.upc,
    required this.descripcion,
    required this.unidades,
    required this.ventaNeta,
  });

  final String? art;
  final String? upc;
  final String? descripcion;
  final double unidades;
  final double ventaNeta;

  factory VentasProducto.fromJson(Map<String, dynamic> json) {
    return VentasProducto(
      art: json['art']?.toString(),
      upc: json['upc']?.toString(),
      descripcion: json['descripcion']?.toString(),
      unidades: VentasResumen._number(json['unidades']),
      ventaNeta: VentasResumen._number(json['ventaNeta']),
    );
  }
}

class VentasSucursal {
  const VentasSucursal({
    required this.suc,
    required this.nombre,
    required this.ventaBruta,
    required this.ventaNeta,
    required this.tickets,
    required this.ventaNetaAnterior,
    required this.ticketsAnteriores,
    required this.crecimientoPorcentual,
    required this.participacionPorcentual,
  });

  final String? suc;
  final String? nombre;
  final double ventaBruta;
  final double ventaNeta;
  final int tickets;
  final double ventaNetaAnterior;
  final int ticketsAnteriores;
  final double? crecimientoPorcentual;
  final double participacionPorcentual;

  factory VentasSucursal.fromJson(Map<String, dynamic> json) {
    return VentasSucursal(
      suc: json['suc']?.toString(),
      nombre: json['nombre']?.toString(),
      ventaBruta: VentasResumen._number(json['ventaBruta']),
      ventaNeta: VentasResumen._number(json['ventaNeta']),
      tickets: VentasResumen._number(json['tickets']).round(),
      ventaNetaAnterior: VentasResumen._number(json['ventaNetaAnterior']),
      ticketsAnteriores: VentasResumen._number(
        json['ticketsAnteriores'],
      ).round(),
      crecimientoPorcentual: json['crecimientoPorcentual'] == null
          ? null
          : VentasResumen._number(json['crecimientoPorcentual']),
      participacionPorcentual: VentasResumen._number(
        json['participacionPorcentual'],
      ),
    );
  }
}

class VentasProyeccionMes {
  const VentasProyeccionMes({
    required this.mes,
    required this.etiqueta,
    required this.peso,
    required this.conservador,
    required this.base,
    required this.optimista,
    required this.ventaReal,
    required this.diferenciaBase,
    required this.ventaRealAcumulada,
    required this.metaBaseAcumulada,
    required this.diferenciaBaseAcumulada,
    required this.cumplimientoBaseAcumulado,
  });
  final int mes;
  final String etiqueta;
  final double peso;
  final double conservador;
  final double base;
  final double optimista;
  final double ventaReal;
  final double diferenciaBase;
  final double ventaRealAcumulada;
  final double metaBaseAcumulada;
  final double diferenciaBaseAcumulada;
  final double cumplimientoBaseAcumulado;

  factory VentasProyeccionMes.fromJson(Map<String, dynamic> json) =>
      VentasProyeccionMes(
        mes: VentasResumen._number(json['mes']).round(),
        etiqueta: json['etiqueta']?.toString() ?? '',
        peso: VentasResumen._number(json['peso']),
        conservador: VentasResumen._number(json['conservador']),
        base: VentasResumen._number(json['base']),
        optimista: VentasResumen._number(json['optimista']),
        ventaReal: VentasResumen._number(json['ventaReal']),
        diferenciaBase: VentasResumen._number(json['diferenciaBase']),
        ventaRealAcumulada: VentasResumen._number(json['ventaRealAcumulada']),
        metaBaseAcumulada: VentasResumen._number(json['metaBaseAcumulada']),
        diferenciaBaseAcumulada: VentasResumen._number(
          json['diferenciaBaseAcumulada'],
        ),
        cumplimientoBaseAcumulado: VentasResumen._number(
          json['cumplimientoBaseAcumulado'],
        ),
      );
}

class VentasProyeccionHistorico {
  const VentasProyeccionHistorico({
    required this.anio,
    required this.mes,
    required this.ventaNeta,
  });
  final int anio;
  final int mes;
  final double ventaNeta;

  factory VentasProyeccionHistorico.fromJson(Map<String, dynamic> json) =>
      VentasProyeccionHistorico(
        anio: VentasResumen._number(json['anio']).round(),
        mes: VentasResumen._number(json['mes']).round(),
        ventaNeta: VentasResumen._number(json['ventaNeta']),
      );
}

class VentasProyeccionSucursal {
  const VentasProyeccionSucursal({required this.suc, required this.nombre});
  final String suc;
  final String nombre;

  factory VentasProyeccionSucursal.fromJson(Map<String, dynamic> json) =>
      VentasProyeccionSucursal(
        suc: json['suc']?.toString() ?? '',
        nombre: json['nombre']?.toString() ?? '',
      );
}

class VentasProyeccionSucursalDesempeno {
  const VentasProyeccionSucursalDesempeno({
    required this.suc,
    required this.nombre,
    required this.metaBase,
    required this.ventaReal,
    required this.diferencia,
    required this.cumplimiento,
  });
  final String suc;
  final String nombre;
  final double metaBase;
  final double ventaReal;
  final double diferencia;
  final double cumplimiento;

  factory VentasProyeccionSucursalDesempeno.fromJson(
    Map<String, dynamic> json,
  ) => VentasProyeccionSucursalDesempeno(
    suc: json['suc']?.toString() ?? '',
    nombre: json['nombre']?.toString() ?? '',
    metaBase: VentasResumen._number(json['metaBase']),
    ventaReal: VentasResumen._number(json['ventaReal']),
    diferencia: VentasResumen._number(json['diferencia']),
    cumplimiento: VentasResumen._number(json['cumplimiento']),
  );
}

class VentasProyeccion {
  const VentasProyeccion({
    required this.anioObjetivo,
    required this.suc,
    required this.conservador,
    required this.base,
    required this.optimista,
    required this.cierreBaseAnterior,
    required this.historico,
    required this.meses,
    required this.sucursales,
    required this.desempenoSucursales,
    required this.puedeModificarPorcentajes,
    required this.crecimientoConservador,
    required this.crecimientoBase,
    required this.crecimientoOptimista,
    required this.ventaRealObjetivo,
    required this.diferenciaBase,
    required this.cumplimientoBase,
  });
  final int anioObjetivo;
  final String? suc;
  final double conservador;
  final double base;
  final double optimista;
  final double cierreBaseAnterior;
  final List<VentasProyeccionHistorico> historico;
  final List<VentasProyeccionMes> meses;
  final List<VentasProyeccionSucursal> sucursales;
  final List<VentasProyeccionSucursalDesempeno> desempenoSucursales;
  final bool puedeModificarPorcentajes;
  final double crecimientoConservador;
  final double crecimientoBase;
  final double crecimientoOptimista;
  final double ventaRealObjetivo;
  final double diferenciaBase;
  final double cumplimientoBase;

  factory VentasProyeccion.fromJson(Map<String, dynamic> json) {
    final filtros = json['filtros'] is Map
        ? Map<String, dynamic>.from(json['filtros'] as Map)
        : const <String, dynamic>{};
    final escenarios = json['escenarios'] is Map
        ? Map<String, dynamic>.from(json['escenarios'] as Map)
        : const <String, dynamic>{};
    final historico = json['historico'] is List
        ? json['historico'] as List<dynamic>
        : const <dynamic>[];
    final meses = json['meses'] is List
        ? json['meses'] as List<dynamic>
        : const <dynamic>[];
    final sucursales = json['sucursales'] is List
        ? json['sucursales'] as List<dynamic>
        : const <dynamic>[];
    final desempeno = json['desempenoSucursales'] is List
        ? json['desempenoSucursales'] as List<dynamic>
        : const <dynamic>[];
    final permisos = json['permisos'] is Map
        ? Map<String, dynamic>.from(json['permisos'] as Map)
        : const <String, dynamic>{};
    final configuracion = json['configuracionPorcentajes'] is Map
        ? Map<String, dynamic>.from(json['configuracionPorcentajes'] as Map)
        : const <String, dynamic>{};
    return VentasProyeccion(
      anioObjetivo: VentasResumen._number(filtros['anioObjetivo']).round(),
      suc: filtros['suc']?.toString(),
      conservador: VentasResumen._number(escenarios['conservador']),
      base: VentasResumen._number(escenarios['base']),
      optimista: VentasResumen._number(escenarios['optimista']),
      cierreBaseAnterior: VentasResumen._number(json['cierreBaseAnterior']),
      historico: historico
          .whereType<Map>()
          .map(
            (e) => VentasProyeccionHistorico.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(growable: false),
      meses: meses
          .whereType<Map>()
          .map(
            (e) => VentasProyeccionMes.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      sucursales: sucursales
          .whereType<Map>()
          .map(
            (e) =>
                VentasProyeccionSucursal.fromJson(Map<String, dynamic>.from(e)),
          )
          .where((e) => e.suc.isNotEmpty)
          .toList(growable: false),
      desempenoSucursales: desempeno
          .whereType<Map>()
          .map(
            (e) => VentasProyeccionSucursalDesempeno.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .where((e) => e.suc.isNotEmpty)
          .toList(growable: false),
      puedeModificarPorcentajes: permisos['puedeModificarPorcentajes'] == true,
      crecimientoConservador: VentasResumen._number(
        configuracion['conservador'],
      ),
      crecimientoBase: VentasResumen._number(configuracion['base']),
      crecimientoOptimista: VentasResumen._number(configuracion['optimista']),
      ventaRealObjetivo: VentasResumen._number(json['ventaRealObjetivo']),
      diferenciaBase: VentasResumen._number(json['diferenciaBase']),
      cumplimientoBase: VentasResumen._number(json['cumplimientoBase']),
    );
  }
}
