import 'dart:typed_data';

import 'package:dio/dio.dart';

const int jrqPageSize = 50;

class JrqTableDefinition {
  const JrqTableDefinition({
    required this.name,
    required this.label,
    required this.columns,
    this.parentColumn,
  });

  final String name;
  final String label;
  final List<String> columns;
  final String? parentColumn;

  String get path => name.toLowerCase();
}

const List<JrqTableDefinition> jrqTables = [
  JrqTableDefinition(
    name: 'JRQ_DEPA',
    label: 'Departamento',
    columns: ['DEPA', 'DDEPA'],
  ),
  JrqTableDefinition(
    name: 'JRQ_SUBD',
    label: 'Subdepartamento',
    columns: ['SUBD', 'DSUBD', 'DEPA'],
    parentColumn: 'DEPA',
  ),
  JrqTableDefinition(
    name: 'JRQ_CLAS',
    label: 'Clase',
    columns: ['CLAS', 'DCLAS', 'SUBD'],
    parentColumn: 'SUBD',
  ),
  JrqTableDefinition(
    name: 'JRQ_SCLA',
    label: 'Subclase',
    columns: ['SCLA', 'DSCLA', 'CLAS'],
    parentColumn: 'CLAS',
  ),
  JrqTableDefinition(
    name: 'JRQ_SCLA2',
    label: 'Subclase 2',
    columns: ['SCLA2', 'DSCLA2', 'SCLA'],
    parentColumn: 'SCLA',
  ),
  JrqTableDefinition(
    name: 'JRQ_GUIA',
    label: 'Guía',
    columns: ['GUIA', 'DESCORT', 'SCLA2'],
    parentColumn: 'SCLA2',
  ),
];

class JrqPageResult {
  const JrqPageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<Map<String, dynamic>> items;
  final int total;
  final int page;
  final int pageSize;

  factory JrqPageResult.fromJson(Map<String, dynamic> json) => JrqPageResult(
    items: (json['items'] as List<dynamic>? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList(growable: false),
    total: (json['total'] as num?)?.toInt() ?? 0,
    page: (json['page'] as num?)?.toInt() ?? 1,
    pageSize: (json['pageSize'] as num?)?.toInt() ?? jrqPageSize,
  );
}

class JrqImportRow {
  const JrqImportRow({
    required this.fila,
    required this.clave,
    required this.accion,
    required this.antes,
    required this.despues,
    required this.error,
  });

  final int fila;
  final Object? clave;
  final String accion;
  final Object? antes;
  final Object? despues;
  final String? error;

  bool get hasError => error != null && error!.trim().isNotEmpty;

  factory JrqImportRow.fromJson(Map<String, dynamic> json) => JrqImportRow(
    fila: (json['fila'] as num?)?.toInt() ?? 0,
    clave: json['clave'],
    accion: (json['accion'] ?? '').toString(),
    antes: json['antes'],
    despues: json['despues'],
    error: json['error']?.toString(),
  );
}

class JrqImportResult {
  const JrqImportResult({
    required this.rows,
    required this.token,
    required this.aplicado,
  });

  final List<JrqImportRow> rows;
  final String? token;
  final bool aplicado;

  bool get hasErrors => rows.any((row) => row.hasError);

  factory JrqImportResult.fromJson(Map<String, dynamic> json) =>
      JrqImportResult(
        rows: (json['rows'] as List<dynamic>? ?? const [])
            .map(
              (row) =>
                  JrqImportRow.fromJson(Map<String, dynamic>.from(row as Map)),
            )
            .toList(growable: false),
        token: json['token']?.toString(),
        aplicado: json['aplicado'] == true || json['aplicado'] == 1,
      );
}

class JrqApi {
  JrqApi(this._dio, {required this.front});

  final Dio _dio;
  final String front;

  Future<JrqPageResult> fetchTable(
    JrqTableDefinition table, {
    int page = 1,
    String search = '',
    String? parent,
    String? ancestorLevel,
    String? ancestor,
  }) async {
    final query = <String, dynamic>{
      'front': front,
      'page': page,
      'search': search,
    };
    if (parent != null && parent.trim().isNotEmpty) {
      query['parent'] = parent.trim();
    }
    if (ancestorLevel != null && ancestor != null) {
      query['ancestorLevel'] = ancestorLevel;
      query['ancestor'] = ancestor;
    }
    final response = await _dio.get<Map<String, dynamic>>(
      '/jrq/${table.path}',
      queryParameters: query,
    );
    return JrqPageResult.fromJson(response.data ?? const {});
  }

  Future<Uint8List> download(String endpoint) async {
    final response = await _dio.get<List<int>>(
      endpoint,
      queryParameters: {'front': front},
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null) throw const FormatException('El archivo está vacío.');
    return Uint8List.fromList(bytes);
  }

  Future<JrqImportResult> preview({
    required JrqTableDefinition table,
    required List<int> bytes,
    required String filename,
  }) => _upload(table, bytes, filename, apply: false);

  Future<JrqImportResult> apply({
    required JrqTableDefinition table,
    required List<int> bytes,
    required String filename,
    required String token,
  }) => _upload(table, bytes, filename, apply: true, token: token);

  Future<JrqImportResult> _upload(
    JrqTableDefinition table,
    List<int> bytes,
    String filename, {
    required bool apply,
    String? token,
  }) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      if (apply) 'token': token,
    });
    final response = await _dio.post<Map<String, dynamic>>(
      '/jrq/${table.path}/${apply ? 'aplicar' : 'preview'}',
      data: form,
      queryParameters: {'front': front},
      options: Options(contentType: 'multipart/form-data'),
    );
    return JrqImportResult.fromJson(response.data ?? const {});
  }
}
