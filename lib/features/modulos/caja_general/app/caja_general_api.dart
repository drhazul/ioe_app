import 'package:dio/dio.dart';
import 'package:ioe_app/features/masterdata/sucursales/sucursales_models.dart';

import 'caja_general_models.dart';

class CajaGeneralApi {
  CajaGeneralApi(this.dio);

  final Dio dio;

  Future<List<OperadorCaja>> fetchOperadores() async {
    final res = await dio.get('/caja-general/operadores');
    final items = _toMap(res.data)['items'] as List;
    return items.map((row) => OperadorCaja.fromJson(_toMap(row))).toList();
  }

  Future<List<SucursalModel>> fetchSucursalesAutorizadas() async {
    final res = await dio.get('/caja-general/sucursales');
    final data = _toMap(res.data);
    final items = data['items'];
    if (items is! List) return const [];

    final byCode = <String, SucursalModel>{};
    for (final row in items.whereType<Map>()) {
      final sucursal = SucursalModel.fromJson(Map<String, dynamic>.from(row));
      final code = sucursal.suc.trim().toUpperCase();
      if (code.isEmpty || code == '000') continue;
      byCode.putIfAbsent(
        code,
        () => SucursalModel(
          suc: code,
          desc: sucursal.desc,
          encar: sucursal.encar,
          zona: sucursal.zona,
          rfc: sucursal.rfc,
          direccion: sucursal.direccion,
          contacto: sucursal.contacto,
          ivaIntegrado: sucursal.ivaIntegrado,
        ),
      );
    }
    final result = byCode.values.toList(growable: false)
      ..sort((a, b) => a.suc.compareTo(b.suc));
    return result;
  }

  Future<CajaGeneralOpvResumen> fetchResumenOpv({
    required String suc,
    required DateTime fecha,
    required String opv,
    String tipo = 'GLOBAL',
  }) async {
    final tipoOperacion = tipo.trim().toUpperCase();
    final res = await dio.get(
      '/caja-general/opv/resumen',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'opv': opv.trim(),
        'tipo': tipoOperacion,
      },
    );
    return CajaGeneralOpvResumen.fromJson(_toMap(res.data));
  }

  Future<CajaGeneralGlobalResumen> fetchResumenGlobal({
    required String suc,
    required DateTime fecha,
    String tipo = 'GLOBAL',
  }) async {
    final tipoOperacion = tipo.trim().toUpperCase();
    final res = await dio.get(
      '/caja-general/global/resumen',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'tipo': tipoOperacion,
      },
    );
    return CajaGeneralGlobalResumen.fromJson(_toMap(res.data));
  }

  Future<List<CajaGeneralPendiente>> fetchPendientes({
    required String suc,
    required DateTime fecha,
    String tipo = 'GLOBAL',
  }) async {
    final tipoOperacion = tipo.trim().toUpperCase();
    final res = await dio.get(
      '/caja-general/opv/pendientes',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'tipo': tipoOperacion,
      },
    );
    final data = _toMap(res.data);
    final itemsRaw = data['items'];
    if (itemsRaw is! List) return const [];
    return itemsRaw
        .whereType<Map>()
        .map(
          (row) =>
              CajaGeneralPendiente.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  Future<List<CajaGeneralPendienteTransaccion>> fetchPendienteTransacciones({
    required String suc,
    required DateTime fecha,
    required String opv,
    required String tipo,
  }) async {
    final res = await dio.get(
      '/caja-general/opv/pendiente-transacciones',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'opv': opv.trim(),
        'tipo': tipo.trim().toUpperCase(),
      },
    );
    final data = _toMap(res.data);
    final itemsRaw = data['items'];
    if (itemsRaw is! List) return const [];
    return itemsRaw
        .whereType<Map>()
        .map(
          (row) => CajaGeneralPendienteTransaccion.fromJson(
            Map<String, dynamic>.from(row),
          ),
        )
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> cerrarEntregaOpv({
    required String suc,
    required DateTime fecha,
    required String opv,
    String? ter,
    String? user,
    List<CerrarEntregaFormaInput> entregas = const [],
  }) async {
    const tipoOperacion = 'GLOBAL';
    final res = await dio.post(
      '/caja-general/opv/cerrar',
      data: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'opv': opv.trim(),
        'tipo': tipoOperacion,
        if ((ter ?? '').trim().isNotEmpty) 'ter': ter!.trim(),
        if ((user ?? '').trim().isNotEmpty) 'user': user!.trim(),
        if (entregas.isNotEmpty)
          'entregas': entregas
              .map((e) => {'form': e.form.trim(), 'impe': e.impe})
              .toList(growable: false),
      },
    );
    return _toMap(res.data);
  }

  Future<Map<String, dynamic>> reactivarEntregaOpv({
    required String suc,
    required DateTime fecha,
    required String opv,
    String? ter,
    String? user,
    String? authPassword,
  }) async {
    final res = await dio.post(
      '/caja-general/opv/reactivar',
      data: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'opv': opv.trim(),
        if ((ter ?? '').trim().isNotEmpty) 'ter': ter!.trim(),
        if ((user ?? '').trim().isNotEmpty) 'user': user!.trim(),
        if ((authPassword ?? '').trim().isNotEmpty)
          'authPassword': authPassword!.trim(),
      },
    );
    return _toMap(res.data);
  }

  Future<Map<String, dynamic>> fetchReporteOpv({
    required String suc,
    required DateTime fecha,
    required String opv,
    required String tipo,
  }) async {
    final res = await dio.get(
      '/caja-general/opv/reporte',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'opv': opv.trim(),
        'tipo': tipo.trim().toUpperCase(),
      },
    );
    return _toMap(res.data);
  }

  Future<Map<String, dynamic>> fetchReporteGlobal({
    required String suc,
    required DateTime fecha,
    required String tipo,
  }) async {
    final res = await dio.get(
      '/caja-general/global/reporte',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'tipo': tipo.trim().toUpperCase(),
      },
    );
    return _toMap(res.data);
  }

  Future<Map<String, dynamic>> fetchExcelGlobal({
    required String suc,
    required DateTime fecha,
  }) async {
    final res = await dio.get(
      '/caja-general/global/excel',
      queryParameters: {'suc': suc.trim(), 'fcn': _formatSqlDate(fecha)},
    );
    return _toMap(res.data);
  }

  Future<List<CajaGeneralFormaDetalle>> fetchDetalleFormaOpv({
    required String suc,
    required DateTime fecha,
    required String opv,
    required String tipo,
    required String form,
  }) async {
    final res = await dio.get(
      '/caja-general/opv/forma-detalle',
      queryParameters: {
        'suc': suc.trim(),
        'fcn': _formatSqlDate(fecha),
        'opv': opv.trim(),
        'tipo': tipo.trim().toUpperCase(),
        'form': form.trim().toUpperCase(),
      },
    );
    final data = _toMap(res.data);
    final itemsRaw = data['items'];
    if (itemsRaw is! List) return const [];
    return itemsRaw
        .whereType<Map>()
        .map(
          (row) =>
              CajaGeneralFormaDetalle.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  String _formatSqlDate(DateTime value) {
    final normalized = DateTime(value.year, value.month, value.day);
    final y = normalized.year.toString().padLeft(4, '0');
    final m = normalized.month.toString().padLeft(2, '0');
    final d = normalized.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> _toMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return <String, dynamic>{};
  }
}

class CerrarEntregaFormaInput {
  const CerrarEntregaFormaInput({required this.form, required this.impe});

  final String form;
  final double impe;
}
