import 'package:dio/dio.dart';
import 'dart:typed_data';

import 'ordenes_trabajo_models.dart';

class OrdenesTrabajoApi {
  OrdenesTrabajoApi(this.dio);

  final Dio dio;

  Future<OrdenTrabajoPanelResponse> fetchPanel(
    OrdenesTrabajoFilter filter,
  ) async {
    final res = await dio.get(
      '/ordenes-trabajo',
      queryParameters: filter.toQuery(),
    );
    return OrdenTrabajoPanelResponse.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<Map<String, dynamic>> fetchMermasAutorizadas({
    String? suc,
    String? iordAutorizacion,
    String? iordOriginal,
    String? iord,
    String? idfol,
    String? client,
    String? tipo,
    String? labor,
    String? asign,
    String? otrosTipo,
    List<int>? motivos,
    String? fecIni,
    String? fecFin,
    int page = 1,
    int pageSize = 25,
  }) async {
    final res = await dio.get(
      '/ordenes-trabajo/mermas-autorizadas',
      queryParameters: {
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim(),
        if ((iordAutorizacion ?? '').trim().isNotEmpty)
          'iordAutorizacion': iordAutorizacion!.trim(),
        if ((iordOriginal ?? '').trim().isNotEmpty)
          'iordOriginal': iordOriginal!.trim(),
        if ((iord ?? '').trim().isNotEmpty) 'iord': iord!.trim(),
        if ((idfol ?? '').trim().isNotEmpty) 'idfol': idfol!.trim(),
        if ((client ?? '').trim().isNotEmpty) 'client': client!.trim(),
        if ((tipo ?? '').trim().isNotEmpty) 'tipo': tipo!.trim(),
        if ((labor ?? '').trim().isNotEmpty) 'labor': labor!.trim(),
        if ((asign ?? '').trim().isNotEmpty) 'asign': asign!.trim(),
        if ((otrosTipo ?? '').trim().isNotEmpty) 'otrosTipo': otrosTipo!.trim(),
        if (motivos != null && motivos.isNotEmpty) 'motivos': motivos.join(','),
        if ((fecIni ?? '').trim().isNotEmpty) 'fecIni': fecIni!.trim(),
        if ((fecFin ?? '').trim().isNotEmpty) 'fecFin': fecFin!.trim(),
        'page': page,
        'pageSize': pageSize,
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> fetchMermasAutorizadasFilterOptions({
    String? suc,
  }) async {
    final res = await dio.get(
      '/ordenes-trabajo/mermas-autorizadas/filtros',
      queryParameters: {if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim()},
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Uint8List> exportMermasAutorizadas({
    String? suc,
    String? iordAutorizacion,
    String? iordOriginal,
    String? iord,
    String? idfol,
    String? client,
    String? tipo,
    String? labor,
    String? asign,
    String? otrosTipo,
    List<int>? motivos,
    String? fecIni,
    String? fecFin,
  }) async {
    final res = await dio.get<List<int>>(
      '/ordenes-trabajo/mermas-autorizadas/excel',
      queryParameters: {
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim(),
        if ((iordAutorizacion ?? '').trim().isNotEmpty)
          'iordAutorizacion': iordAutorizacion!.trim(),
        if ((iordOriginal ?? '').trim().isNotEmpty)
          'iordOriginal': iordOriginal!.trim(),
        if ((iord ?? '').trim().isNotEmpty) 'iord': iord!.trim(),
        if ((idfol ?? '').trim().isNotEmpty) 'idfol': idfol!.trim(),
        if ((client ?? '').trim().isNotEmpty) 'client': client!.trim(),
        if ((tipo ?? '').trim().isNotEmpty) 'tipo': tipo!.trim(),
        if ((labor ?? '').trim().isNotEmpty) 'labor': labor!.trim(),
        if ((asign ?? '').trim().isNotEmpty) 'asign': asign!.trim(),
        if ((otrosTipo ?? '').trim().isNotEmpty) 'otrosTipo': otrosTipo!.trim(),
        if (motivos != null && motivos.isNotEmpty) 'motivos': motivos.join(','),
        if ((fecIni ?? '').trim().isNotEmpty) 'fecIni': fecIni!.trim(),
        if ((fecFin ?? '').trim().isNotEmpty) 'fecFin': fecFin!.trim(),
      },
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = res.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('La API no devolvió un archivo Excel');
    }
    return Uint8List.fromList(bytes);
  }

  Future<Uint8List> exportExcel(OrdenesTrabajoFilter filter) async {
    final res = await dio.get<List<int>>(
      '/ordenes-trabajo/export/excel',
      queryParameters: filter.toQuery(),
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = res.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('La API no devolvió un archivo Excel');
    }
    return Uint8List.fromList(bytes);
  }

  Future<OrdenTrabajoDetalleResponse> fetchDetail(String iord) async {
    final res = await dio.get(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/detalle',
    );
    return OrdenTrabajoDetalleResponse.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoCambioMermaContext> fetchCambioMermaContext(
    String iord, {
    required int tipo,
  }) async {
    final res = await dio.get(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/context',
      queryParameters: {'tipo': tipo},
    );
    return OrdenTrabajoCambioMermaContext.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoActionResult> cancelarCambioMerma(
    String iord, {
    required int tipo,
    required String motivoCancelacion,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/cancelar',
      data: {'tipo': tipo, 'motivoCancelacion': motivoCancelacion.trim()},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoCambioMermaContext> prepararCambioMerma(
    String iord, {
    required int tipo,
    double? ctdCM,
    String? motivo,
    int? motr,
  }) async {
    final cleanMotivo = (motivo ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/preparar',
      data: {
        'tipo': tipo,
        'ctdCM': ?ctdCM,
        if (cleanMotivo.isNotEmpty) 'motivo': cleanMotivo,
        'motr': ?motr,
      },
    );
    return OrdenTrabajoCambioMermaContext.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoCambioMermaContext> solicitarAutorizacionCambioMerma(
    String iord, {
    required int tipo,
    required double ctdCM,
    double? pvtaNuevo,
    String? artNuevo,
    String? motivo,
    int? motr,
    int? labor,
    String? asign,
    String? cajero,
    String? docDif,
    bool? crearNuevaOrd,
  }) async {
    final cleanArtNuevo = (artNuevo ?? '').trim();
    final cleanMotivo = (motivo ?? '').trim();
    final cleanAsign = (asign ?? '').trim();
    final cleanCajero = (cajero ?? '').trim();
    final cleanDocDif = (docDif ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/solicitar-autorizacion',
      data: {
        'tipo': tipo,
        'ctdCM': ctdCM,
        'pvtaNuevo': ?pvtaNuevo,
        if (cleanArtNuevo.isNotEmpty) 'artNuevo': cleanArtNuevo,
        if (cleanMotivo.isNotEmpty) 'motivo': cleanMotivo,
        'motr': ?motr,
        'labor': ?labor,
        if (cleanAsign.isNotEmpty) 'asign': cleanAsign,
        if (cleanCajero.isNotEmpty) 'cajero': cleanCajero,
        if (cleanDocDif.isNotEmpty) 'docDif': cleanDocDif,
        'crearNuevaOrd': ?crearNuevaOrd,
      },
    );
    return OrdenTrabajoCambioMermaContext.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoCambioMermaContext> actualizarArticuloCambioMerma(
    String iord, {
    required int tipo,
    required String artNuevo,
    double? pvtaNuevo,
  }) async {
    final cleanArtNuevo = artNuevo.trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/actualizar-articulo',
      data: {'tipo': tipo, 'artNuevo': cleanArtNuevo, 'pvtaNuevo': ?pvtaNuevo},
    );
    return OrdenTrabajoCambioMermaContext.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoCambioMermaContext> autorizarCambioMerma(
    String iord, {
    required int tipo,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/autorizar',
      data: {'tipo': tipo},
    );
    return OrdenTrabajoCambioMermaContext.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoCambioMermaContext> retrabajoCambioMerma(
    String iord, {
    required int tipo,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/retrabajo',
      data: {'tipo': tipo},
    );
    return OrdenTrabajoCambioMermaContext.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrdenTrabajoActionResult> crearCambioMerma(
    String iord, {
    required int tipo,
    double? ctdCM,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-merma/crear',
      data: {'tipo': tipo, 'ctdCM': ?ctdCM},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoDetalleResponse> saveDetail(
    String iord, {
    int? labor,
    String? tipo,
    String? hrEnt,
    String? comentarios,
    String? suc,
    required List<Map<String, dynamic>> details,
  }) async {
    final cleanComments = (comentarios ?? '').trim();
    final cleanTipo = (tipo ?? '').trim().toUpperCase();
    final cleanHrEnt = (hrEnt ?? '').trim();
    final payloadDetails = details
        .map(
          (line) => <String, dynamic>{
            if ((line['iordp']?.toString().trim() ?? '').isNotEmpty)
              'iordp': line['iordp'].toString().trim(),
            if ((line['job']?.toString().trim() ?? '').isNotEmpty)
              'job': line['job'].toString().trim(),
            'esf': line['esf']?.toString().trim() ?? '',
            'cil': line['cil']?.toString().trim() ?? '',
            'eje': line['eje']?.toString().trim() ?? '',
          },
        )
        .toList(growable: false);

    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/detalle/guardar',
      data: {
        'labor': ?labor,
        if (cleanTipo.isNotEmpty) 'tipo': cleanTipo,
        if (cleanHrEnt.isNotEmpty) 'hrEnt': cleanHrEnt,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
        'comentarios': cleanComments,
        'details': payloadDetails,
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final data = map['data'];
    if (data is Map) {
      return OrdenTrabajoDetalleResponse.fromJson(
        Map<String, dynamic>.from(data),
      );
    }
    return fetchDetail(iord);
  }

  Future<OrdenTrabajoActionResult> autorizar(String iord) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/autorizar',
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> enviar(
    String iord, {
    String? asign,
    double? labor,
  }) async {
    final asignValue = (asign ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/enviar',
      data: {if (asignValue.isNotEmpty) 'asign': asignValue, 'labor': ?labor},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdEnviar(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/enviar/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdRecibir(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/recibir/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<List<OrdenTrabajoColaboradorOption>> fetchAsignarColaboradores(
    String suc, {
    String? depto,
  }) async {
    final cleanSuc = suc.trim();
    final res = await dio.get(
      '/ordenes-trabajo/asignar/colaboradores',
      queryParameters: {
        'suc': cleanSuc,
        if ((depto ?? '').trim().isNotEmpty) 'depto': depto!.trim(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawItems = (map['items'] as List?) ?? const [];
    return rawItems
        .whereType<Map>()
        .map(
          (item) => OrdenTrabajoColaboradorOption.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((item) => item.idopv.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<List<OrdenTrabajoColaboradorOption>>
  fetchMermaAnalistaColaboradores() async {
    final res = await dio.get('/ordenes-trabajo/merma/colaboradores-analista');
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawItems = (map['items'] as List?) ?? const [];
    return rawItems
        .whereType<Map>()
        .map(
          (item) => OrdenTrabajoColaboradorOption.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((item) => item.idopv.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<List<OrdenTrabajoSucursalOption>> fetchSucursales() async {
    final res = await dio.get('/dat-suc');
    final rawItems = (res.data as List?) ?? const [];
    return rawItems
        .whereType<Map>()
        .map(
          (item) => OrdenTrabajoSucursalOption.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((item) => item.suc.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<List<OrdenTrabajoColaboradorOption>> fetchMermaCajeros() async {
    final res = await dio.get('/ordenes-trabajo/merma/cajeros');
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawItems = (map['items'] as List?) ?? const [];
    return rawItems
        .whereType<Map>()
        .map(
          (item) => OrdenTrabajoColaboradorOption.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((item) => item.idopv.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdAsignar(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/asignar/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdTrabajoTerminado(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/trabajo-terminado/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdRegresarIncidencia(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/regresar-incidencia/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdRegresarTienda(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/regresar-tienda/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<OrdenTrabajoEnviarRelacionItem> validarOrdEntregar(
    String code, {
    String? suc,
  }) async {
    final cleanCode = code.trim();
    final res = await dio.post(
      '/ordenes-trabajo/entregar/validar',
      data: {
        'code': cleanCode,
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawData = map['data'];
    if (rawData is! Map) {
      throw const FormatException('Respuesta inválida de validación de ORD');
    }
    return OrdenTrabajoEnviarRelacionItem.fromJson(
      Map<String, dynamic>.from(rawData),
    );
  }

  Future<List<OrdenTrabajoMotivoMovimientoOption>> fetchMotivosMovimiento({
    required int tipo,
  }) async {
    final res = await dio.get(
      '/ordenes-trabajo/motivos-movimiento',
      queryParameters: {'tipo': tipo},
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    final rawItems = (map['items'] as List?) ?? const [];
    return rawItems
        .whereType<Map>()
        .map(
          (item) => OrdenTrabajoMotivoMovimientoOption.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((item) => item.id > 0 && item.label.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<OrdenTrabajoActionResult> enviarLote(List<String> iords) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/enviar/lote',
      data: {'iords': normalized},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> anularLote(
    List<String> iords, {
    String? motivo,
  }) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/anular/lote',
      data: {
        'iords': normalized,
        if ((motivo ?? '').trim().isNotEmpty) 'motivo': motivo!.trim(),
      },
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> recibirLote(List<String> iords) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/recibir/lote',
      data: {'iords': normalized},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> asignarLote(
    List<String> iords, {
    required String idopv,
  }) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/asignar/lote',
      data: {'iords': normalized, 'idopv': idopv.trim()},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> trabajoTerminadoLote(
    List<String> iords,
  ) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/trabajo-terminado/lote',
      data: {'iords': normalized},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> regresarIncidenciaLote(
    List<String> iords, {
    required int tipom,
  }) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/regresar-incidencia/lote',
      data: {'iords': normalized, 'tipom': tipom},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> regresarTiendaLote(
    List<String> iords,
  ) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/regresar-tienda/lote',
      data: {'iords': normalized},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> rechazarRegresarTiendaLote(
    List<String> iords, {
    required String motivo,
  }) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/regresar-tienda/rechazar',
      data: {'iords': normalized, 'motivo': motivo.trim()},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> asignarLaboratorioLote(
    List<String> iords, {
    required int labor,
  }) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final res = await dio.post(
      '/ordenes-trabajo/asignar-laboratorio/lote',
      data: {'iords': normalized, 'labor': labor},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> entregarLote(List<String> iords) async {
    return entregarLoteConFirma(iords);
  }

  Future<OrdenTrabajoActionResult> entregarLoteConFirma(
    List<String> iords, {
    String? observaciones,
    String? firmaCliente,
  }) async {
    final normalized = iords
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final observacionesValue = (observaciones ?? '').trim();
    final firmaClienteValue = (firmaCliente ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/entregar/lote',
      data: {
        'iords': normalized,
        if (observacionesValue.isNotEmpty) 'observaciones': observacionesValue,
        if (firmaClienteValue.isNotEmpty) 'firmaCliente': firmaClienteValue,
      },
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> recibir(String iord) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/recibir',
      data: const <String, dynamic>{},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> entregar(
    String iord, {
    String? observaciones,
    String? firmaCliente,
  }) async {
    final observacionesValue = (observaciones ?? '').trim();
    final firmaClienteValue = (firmaCliente ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/entregar',
      data: {
        if (observacionesValue.isNotEmpty) 'observaciones': observacionesValue,
        if (firmaClienteValue.isNotEmpty) 'firmaCliente': firmaClienteValue,
      },
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> garantia(
    String iord, {
    String? motivo,
  }) async {
    final motivoValue = (motivo ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/garantia',
      data: {if (motivoValue.isNotEmpty) 'motivo': motivoValue},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> aplicarMermaCambio(
    String iord, {
    required int tipom,
    required int motr,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/aplicar-merma-cambio',
      data: {'tipom': tipom, 'motr': motr},
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> cambioMaterial(
    String iord, {
    required String artNuevo,
    required String motivo,
    int? motr,
    double? labor,
    String? docDif,
  }) async {
    final docDifValue = (docDif ?? '').trim();
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/cambio-material',
      data: {
        'artNuevo': artNuevo.trim(),
        'motivo': motivo.trim(),
        'motr': ?motr,
        'labor': ?labor,
        if (docDifValue.isNotEmpty) 'docDif': docDifValue,
      },
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> merma(
    String iord, {
    required double cantidadMerma,
    required String motivo,
    int? motr,
    bool crearNuevaOrd = true,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/${Uri.encodeComponent(iord)}/merma',
      data: {
        'cantidadMerma': cantidadMerma,
        'motivo': motivo.trim(),
        'motr': ?motr,
        'crearNuevaOrd': crearNuevaOrd,
      },
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> scanRecibir({
    required String code,
    String? suc,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/scan/recibir',
      data: {
        'code': code.trim(),
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    return _actionFrom(res);
  }

  Future<OrdenTrabajoActionResult> scanEntregar({
    required String code,
    String? suc,
  }) async {
    final res = await dio.post(
      '/ordenes-trabajo/scan/entregar',
      data: {
        'code': code.trim(),
        if ((suc ?? '').trim().isNotEmpty) 'suc': suc!.trim().toUpperCase(),
      },
    );
    return _actionFrom(res);
  }

  OrdenTrabajoActionResult _actionFrom(Response<dynamic> res) {
    return OrdenTrabajoActionResult.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }
}
