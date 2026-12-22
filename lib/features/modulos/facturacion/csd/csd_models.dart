/// CRUD efectivo para la pantalla de certificados.
class CsdCapabilities {
  const CsdCapabilities({
    required this.canRead,
    required this.canCreate,
    required this.canUpdate,
    required this.canDelete,
  });

  final bool canRead;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;

  factory CsdCapabilities.fromJson(Map<String, dynamic> json) {
    return CsdCapabilities(
      canRead: json['canRead'] == true,
      canCreate: json['canCreate'] == true,
      canUpdate: json['canUpdate'] == true,
      canDelete: json['canDelete'] == true,
    );
  }
}

/// Estado mínimo del certificado que corresponde a un folio QUADRUM.
class CsdFolioEstado {
  const CsdFolioEstado({
    required this.idFol,
    required this.tieneCsd,
    this.noCertificado,
  });

  final String idFol;
  final bool tieneCsd;
  final String? noCertificado;

  factory CsdFolioEstado.fromJson(Map<String, dynamic> json) {
    return CsdFolioEstado(
      idFol: '${json['idFol'] ?? ''}'.trim().toUpperCase(),
      tieneCsd: json['tieneCsd'] == true,
      noCertificado: json['noCertificado'] as String?,
    );
  }
}

/// Un certificado de sello digital (CSD) cargado en la API.
///
/// Nunca trae el `.key` ni la contrasena: la API solo devuelve los datos que
/// se pueden mostrar en pantalla.
class CsdModel {
  const CsdModel({
    required this.rfc,
    required this.noCertificado,
    required this.regimenFiscal,
    required this.codigoPostal,
    required this.validoDesde,
    required this.validoHasta,
    required this.activo,
    this.nombre,
    this.fechaAlta,
    this.usuarioAlta,
    this.quadrumUsuario,
    this.facturaHabilitada = false,
    this.notaCreditoHabilitada = false,
    this.complementoPagoHabilitado = false,
  });

  final String rfc;
  final String? nombre;
  final String noCertificado;
  final String regimenFiscal;
  final String codigoPostal;
  final DateTime? validoDesde;
  final DateTime? validoHasta;
  final bool activo;
  final DateTime? fechaAlta;
  final String? usuarioAlta;

  /// Cuenta de Quadrum con la que timbra este RFC. Null = cuenta propia no configurada.
  final String? quadrumUsuario;
  final bool facturaHabilitada;
  final bool notaCreditoHabilitada;
  final bool complementoPagoHabilitado;

  factory CsdModel.fromJson(Map<String, dynamic> json) {
    return CsdModel(
      rfc: '${json['rfc'] ?? ''}',
      nombre: json['nombre'] as String?,
      noCertificado: '${json['noCertificado'] ?? ''}',
      regimenFiscal: '${json['regimenFiscal'] ?? ''}',
      codigoPostal: '${json['codigoPostal'] ?? ''}',
      validoDesde: _fecha(json['validoDesde']),
      validoHasta: _fecha(json['validoHasta']),
      activo: json['activo'] == true,
      fechaAlta: _fecha(json['fechaAlta']),
      usuarioAlta: json['usuarioAlta'] as String?,
      quadrumUsuario: json['quadrumUsuario'] as String?,
      facturaHabilitada: json['quadrumFacturaHabilitada'] == true,
      notaCreditoHabilitada: json['quadrumNotaCreditoHabilitada'] == true,
      complementoPagoHabilitado:
          json['quadrumComplementoPagoHabilitado'] == true,
    );
  }

  /// Dias que le quedan de vigencia. Negativo si ya vencio.
  int get diasRestantes {
    final hasta = validoHasta;
    if (hasta == null) return 0;
    return hasta.difference(DateTime.now()).inDays;
  }

  /// Un CSD dura 4 anios; un mes de aviso alcanza para renovarlo sin prisas.
  bool get porVencer => activo && diasRestantes >= 0 && diasRestantes <= 30;

  bool get vencido => diasRestantes < 0;

  String get estado {
    if (!activo) return 'REEMPLAZADO';
    if (vencido) return 'VENCIDO';
    if (porVencer) return 'POR VENCER';
    return 'VIGENTE';
  }

  static DateTime? _fecha(dynamic valor) {
    if (valor == null) return null;
    return DateTime.tryParse('$valor')?.toLocal();
  }
}
