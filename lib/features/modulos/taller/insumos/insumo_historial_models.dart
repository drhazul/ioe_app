class InsumoHistorialResult {
  const InsumoHistorialResult({required this.items, required this.total});

  final List<InsumoHistorialItem> items;
  final int total;

  factory InsumoHistorialResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return InsumoHistorialResult(
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (row) => InsumoHistorialItem.fromJson(
                    Map<String, dynamic>.from(row),
                  ),
                )
                .toList(growable: false)
          : const [],
      total: int.tryParse('${json['total']}') ?? 0,
    );
  }
}

class InsumoHistorialCollaborator {
  const InsumoHistorialCollaborator({required this.id, required this.name});

  final String id;
  final String name;

  factory InsumoHistorialCollaborator.fromJson(Map<String, dynamic> json) =>
      InsumoHistorialCollaborator(
        id: _text(json['ID'] ?? json['id']),
        name: _text(json['NOMBRE'] ?? json['nombre']),
      );
}

class InsumoHistorialItem {
  const InsumoHistorialItem({
    required this.id,
    required this.sucursal,
    required this.laboratorio,
    required this.articulo,
    required this.descripcion,
    required this.cantidad,
    required this.colaboradorId,
    required this.colaborador,
    required this.fecha,
  });

  final int id;
  final String sucursal;
  final String laboratorio;
  final String articulo;
  final String descripcion;
  final double cantidad;
  final String colaboradorId;
  final String colaborador;
  final DateTime? fecha;

  factory InsumoHistorialItem.fromJson(Map<String, dynamic> json) {
    final rawDate = json['FCND'] ?? json['fcnd'];
    return InsumoHistorialItem(
      id: int.tryParse('${json['ID'] ?? json['id']}') ?? 0,
      sucursal: _text(json['SUC'] ?? json['suc']),
      laboratorio: _text(json['LAB'] ?? json['lab']),
      articulo: _text(json['ART'] ?? json['art']),
      descripcion: _text(json['DESC'] ?? json['desc'] ?? json['DESCRIPCION']),
      cantidad: _number(json['CTDA'] ?? json['ctda']),
      colaboradorId: _text(json['COLAB'] ?? json['colab']),
      colaborador: _text(json['COLABORADOR'] ?? json['colaborador']),
      fecha: rawDate == null ? null : DateTime.tryParse(rawDate.toString()),
    );
  }
}

String _text(dynamic value) => (value ?? '').toString().trim();

double _number(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse((value ?? '').toString()) ?? 0;
