class AccessModulo {
  final int id;
  final String codigo;
  final String nombre;
  final bool activo;

  const AccessModulo({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.activo,
  });

  factory AccessModulo.fromJson(Map<String, dynamic> json) => AccessModulo(
    id: (json['IDMODULO'] as num).toInt(),
    codigo: json['CODIGO'] as String,
    nombre: json['NOMBRE'] as String,
    activo: json['ACTIVO'] == true || json['ACTIVO'] == 1,
  );
}

class AccessGrupoModulo {
  final int id;
  final String nombre;
  final bool activo;

  const AccessGrupoModulo({
    required this.id,
    required this.nombre,
    required this.activo,
  });

  factory AccessGrupoModulo.fromJson(Map<String, dynamic> json) =>
      AccessGrupoModulo(
        id: (json['IDGRUP_MODULO'] as num).toInt(),
        nombre: json['NOMBRE'] as String,
        activo: json['ACTIVO'] == true || json['ACTIVO'] == 1,
      );
}

class AccessModuloFront {
  final int id;
  final String codigo;
  final String nombre;
  final String? depto;
  final bool activo;

  const AccessModuloFront({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.depto,
    required this.activo,
  });

  factory AccessModuloFront.fromJson(Map<String, dynamic> json) =>
      AccessModuloFront(
        id: (json['IDMOD_FRONT'] as num).toInt(),
        codigo: json['CODIGO'] as String,
        nombre: json['NOMBRE'] as String,
        depto: json['DEPTO'] as String?,
        activo: json['ACTIVO'] == true || json['ACTIVO'] == 1,
      );
}

class AccessGrupoFront {
  final int id;
  final String nombre;
  final bool activo;

  const AccessGrupoFront({
    required this.id,
    required this.nombre,
    required this.activo,
  });

  factory AccessGrupoFront.fromJson(Map<String, dynamic> json) =>
      AccessGrupoFront(
        id: (json['IDGRUPMOD_FRONT'] as num).toInt(),
        nombre: json['NOMBRE'] as String,
        activo: json['ACTIVO'] == true || json['ACTIVO'] == 1,
      );
}

class AccessRole {
  final int id;
  final String codigo;
  final String nombre;
  final bool activo;

  const AccessRole({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.activo,
  });

  factory AccessRole.fromJson(Map<String, dynamic> json) => AccessRole(
    id: (json['IDROL'] as num).toInt(),
    codigo: json['CODIGO'] as String,
    nombre: json['NOMBRE'] as String,
    activo: json['ACTIVO'] == true || json['ACTIVO'] == 1,
  );
}

class AccessUser {
  String get displayName {
    final name = [nombre, apellidos]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' ');
    return name.isEmpty ? username : name;
  }

  final int id;
  final String username;
  final String? nombre;
  final String? apellidos;
  final String? mail;
  final String estatus;
  final int? idDepto;
  final String? deptoNombre;
  final String? suc;
  final String? sucDesc;

  const AccessUser({
    required this.id,
    required this.username,
    required this.nombre,
    required this.apellidos,
    required this.mail,
    required this.estatus,
    required this.idDepto,
    required this.deptoNombre,
    required this.suc,
    required this.sucDesc,
  });

  factory AccessUser.fromJson(Map<String, dynamic> json) => AccessUser(
    id: (json['IDUSUARIO'] as num).toInt(),
    username: json['USERNAME'] as String,
    nombre: json['NOMBRE'] as String?,
    apellidos: json['APELLIDOS'] as String?,
    mail: json['MAIL'] as String?,
    estatus: (json['ESTATUS'] as String?) ?? 'INACTIVO',
    idDepto: (json['IDDEPTO'] as num?)?.toInt(),
    deptoNombre: json['DEPTO_NOMBRE'] as String?,
    suc: json['SUC'] as String?,
    sucDesc: json['SUC_DESC'] as String?,
  );
}

class BackendModuloRef {
  final int id;
  final String codigo;
  final String nombre;

  const BackendModuloRef({
    required this.id,
    required this.codigo,
    required this.nombre,
  });

  factory BackendModuloRef.fromJson(Map<String, dynamic> json) =>
      BackendModuloRef(
        id: (json['idModulo'] as num).toInt(),
        codigo: json['codigo'] as String,
        nombre: json['nombre'] as String,
      );
}

class FrontModuloRef {
  final int id;
  final String codigo;
  final String nombre;
  final String? depto;

  const FrontModuloRef({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.depto,
  });

  factory FrontModuloRef.fromJson(Map<String, dynamic> json) => FrontModuloRef(
    id: (json['idModFront'] as num).toInt(),
    codigo: json['codigo'] as String,
    nombre: json['nombre'] as String,
    depto: json['depto'] as String?,
  );
}

class FrontGroupEnrollment {
  final int idGrupmodFront;
  final String grupoNombre;
  final bool activo;
  final List<FrontModuloRef> mods;

  const FrontGroupEnrollment({
    required this.idGrupmodFront,
    required this.grupoNombre,
    required this.activo,
    required this.mods,
  });

  factory FrontGroupEnrollment.fromJson(Map<String, dynamic> json) =>
      FrontGroupEnrollment(
        idGrupmodFront: (json['idGrupmodFront'] as num).toInt(),
        grupoNombre: json['grupoNombre'] as String,
        activo: json['activo'] == true || json['activo'] == 1,
        mods: (json['mods'] as List<dynamic>)
            .map(
              (e) =>
                  FrontModuloRef.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}

class FrontCrudPermission {
  final int idModFront;
  final String codigoFront;
  final String nombreFront;
  final int idModulo;
  final String codigoBackend;
  final String nombreBackend;
  final bool canRead;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;
  final bool activo;

  const FrontCrudPermission({
    required this.idModFront,
    required this.codigoFront,
    required this.nombreFront,
    required this.idModulo,
    required this.codigoBackend,
    required this.nombreBackend,
    this.canRead = false,
    this.canCreate = false,
    this.canUpdate = false,
    this.canDelete = false,
    this.activo = false,
  });

  factory FrontCrudPermission.fromJson(Map<String, dynamic> json) =>
      FrontCrudPermission(
        idModFront: (json['idModFront'] as num).toInt(),
        codigoFront: json['codigoFront'] as String,
        nombreFront: json['nombreFront'] as String,
        idModulo: (json['idModulo'] as num).toInt(),
        codigoBackend: json['codigoBackend'] as String,
        nombreBackend: json['nombreBackend'] as String,
        canRead: json['canRead'] == true || json['canRead'] == 1,
        canCreate: json['canCreate'] == true || json['canCreate'] == 1,
        canUpdate: json['canUpdate'] == true || json['canUpdate'] == 1,
        canDelete: json['canDelete'] == true || json['canDelete'] == 1,
        activo: json['activo'] == true || json['activo'] == 1,
      );

  bool samePairAs(FrontCrudPermission other) =>
      idModFront == other.idModFront && idModulo == other.idModulo;

  FrontCrudPermission copyWith({
    bool? canRead,
    bool? canCreate,
    bool? canUpdate,
    bool? canDelete,
    bool? activo,
  }) => FrontCrudPermission(
    idModFront: idModFront,
    codigoFront: codigoFront,
    nombreFront: nombreFront,
    idModulo: idModulo,
    codigoBackend: codigoBackend,
    nombreBackend: nombreBackend,
    canRead: canRead ?? this.canRead,
    canCreate: canCreate ?? this.canCreate,
    canUpdate: canUpdate ?? this.canUpdate,
    canDelete: canDelete ?? this.canDelete,
    activo: activo ?? this.activo,
  );

  Map<String, dynamic> toApiJson() => {
    'idModFront': idModFront,
    'idModulo': idModulo,
    'canRead': canRead,
    'canCreate': canCreate,
    'canUpdate': canUpdate,
    'canDelete': canDelete,
    'activo': activo,
  };
}

class EffectiveFrontCrudQuery {
  final String frontCode;
  final String backendCode;

  const EffectiveFrontCrudQuery({
    required this.frontCode,
    required this.backendCode,
  });

  @override
  bool operator ==(Object other) =>
      other is EffectiveFrontCrudQuery &&
      other.frontCode == frontCode &&
      other.backendCode == backendCode;

  @override
  int get hashCode => Object.hash(frontCode, backendCode);
}

class EffectiveFrontCrudPermission {
  final bool canRead;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;
  final bool accesoTotal;

  const EffectiveFrontCrudPermission({
    this.canRead = false,
    this.canCreate = false,
    this.canUpdate = false,
    this.canDelete = false,
    this.accesoTotal = false,
  });

  factory EffectiveFrontCrudPermission.fromJson(Map<String, dynamic> json) =>
      EffectiveFrontCrudPermission(
        canRead: json['canRead'] == true || json['canRead'] == 1,
        canCreate: json['canCreate'] == true || json['canCreate'] == 1,
        canUpdate: json['canUpdate'] == true || json['canUpdate'] == 1,
        canDelete: json['canDelete'] == true || json['canDelete'] == 1,
        accesoTotal: json['accesoTotal'] == true || json['accesoTotal'] == 1,
      );
}
