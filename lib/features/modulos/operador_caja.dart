class OperadorCaja {
  const OperadorCaja({
    required this.username,
    required this.displayName,
    required this.suc,
    required this.estatus,
    required this.rolCodigo,
    required this.rolNombre,
  });

  OperadorCaja.fromJson(Map<String, dynamic> json)
    : username = (json['username'] ?? '').toString().trim(),
      displayName = (json['displayName'] ?? '').toString().trim(),
      suc = json['suc']?.toString(),
      estatus = (json['estatus'] ?? '').toString(),
      rolCodigo = json['rolCodigo']?.toString(),
      rolNombre = json['rolNombre']?.toString();

  final String username;
  final String displayName;
  final String? suc;
  final String estatus;
  final String? rolCodigo;
  final String? rolNombre;
}
