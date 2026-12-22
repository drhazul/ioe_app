import 'package:dio/dio.dart';
import 'dart:typed_data';

import 'ventas_models.dart';

class VentasApi {
  VentasApi(this.dio);

  final Dio dio;

  Future<List<String>> fetchSucursales() async {
    final response = await dio.get('/ventas/sucursales');
    return (response.data as List)
        .map((item) => (item as Map)['suc'] as String)
        .toList();
  }

  Future<Uint8List> exportPdf({
    required String tipo,
    required VentasFiltros filtros,
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    final response = await dio.get<List<int>>(
      '/ventas/export/pdf',
      queryParameters: {
        'tipo': tipo,
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.cliente.trim().isNotEmpty)
          'cliente': filtros.cliente.trim(),
        if (filtros.clienteId.trim().isNotEmpty)
          'clienteId': filtros.clienteId.trim(),
        if (tipo == 'productos' && filtros.producto.trim().isNotEmpty)
          'producto': filtros.producto.trim(),
        if (filtros.productoId.trim().isNotEmpty)
          'productoId': filtros.productoId.trim(),
        'vista': filtros.vista,
        if (filtros.granularidad.trim().isNotEmpty)
          'granularidad': filtros.granularidad,
        if (filtros.compararAnios.trim().isNotEmpty)
          'compararAnios': filtros.compararAnios.trim(),
        if (filtros.periodos.trim().isNotEmpty)
          'periodos': filtros.periodos.trim(),
        if (filtros.excluirMeses.trim().isNotEmpty)
          'excluirMeses': filtros.excluirMeses.trim(),
      },
      options: Options(responseType: ResponseType.bytes),
      onReceiveProgress: onReceiveProgress,
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }

  Future<Uint8List> exportExcel({
    required String tipo,
    required VentasFiltros filtros,
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    final response = await dio.get<List<int>>(
      '/ventas/export/excel',
      queryParameters: {
        'tipo': tipo,
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.cliente.trim().isNotEmpty)
          'cliente': filtros.cliente.trim(),
        if (filtros.clienteId.trim().isNotEmpty)
          'clienteId': filtros.clienteId.trim(),
        if (tipo == 'productos' && filtros.producto.trim().isNotEmpty)
          'producto': filtros.producto.trim(),
        if (filtros.productoId.trim().isNotEmpty)
          'productoId': filtros.productoId.trim(),
        'vista': filtros.vista,
        if (filtros.granularidad.trim().isNotEmpty)
          'granularidad': filtros.granularidad,
        if (filtros.compararAnios.trim().isNotEmpty)
          'compararAnios': filtros.compararAnios.trim(),
        if (filtros.periodos.trim().isNotEmpty)
          'periodos': filtros.periodos.trim(),
        if (filtros.excluirMeses.trim().isNotEmpty)
          'excluirMeses': filtros.excluirMeses.trim(),
      },
      options: Options(responseType: ResponseType.bytes),
      onReceiveProgress: onReceiveProgress,
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }

  Future<VentasResumen> fetchResumen(VentasFiltros filtros) async {
    final response = await dio.get(
      '/ventas/resumen',
      queryParameters: {
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.cliente.trim().isNotEmpty)
          'cliente': filtros.cliente.trim(),
        if (filtros.granularidad.trim().isNotEmpty)
          'granularidad': filtros.granularidad,
        if (filtros.compararAnios.trim().isNotEmpty)
          'compararAnios': filtros.compararAnios.trim(),
        if (filtros.periodos.trim().isNotEmpty)
          'periodos': filtros.periodos.trim(),
        if (filtros.excluirMeses.trim().isNotEmpty)
          'excluirMeses': filtros.excluirMeses.trim(),
      },
    );
    final data = response.data;
    return VentasResumen.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<VentasProyeccion> fetchProyeccion({
    required int anioObjetivo,
    String suc = '',
    double conservador = 0.05,
    double base = 0.10,
    double optimista = 0.15,
  }) async {
    final response = await dio.get(
      '/ventas/proyeccion',
      queryParameters: {
        'anioObjetivo': anioObjetivo,
        'crecimientoConservador': conservador,
        'crecimientoBase': base,
        'crecimientoOptimista': optimista,
        if (suc.trim().isNotEmpty) 'suc': suc.trim(),
      },
    );
    final data = response.data;
    return VentasProyeccion.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<void> saveProyeccionConfig({
    required int anioObjetivo,
    String suc = '',
    required double conservador,
    required double base,
    required double optimista,
  }) async {
    await dio.put(
      '/ventas/proyeccion/configuracion',
      data: {
        'anioObjetivo': anioObjetivo,
        'suc': suc.trim(),
        'crecimientoConservador': conservador,
        'crecimientoBase': base,
        'crecimientoOptimista': optimista,
      },
    );
  }

  Future<Uint8List> exportProyeccionPdf({
    required int anioObjetivo,
    String suc = '',
  }) async {
    final response = await dio.get<List<int>>(
      '/ventas/proyeccion/export/pdf',
      queryParameters: {
        'anioObjetivo': anioObjetivo,
        if (suc.trim().isNotEmpty) 'suc': suc.trim(),
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }

  Future<Uint8List> exportProyeccionExcel({
    required int anioObjetivo,
    String suc = '',
  }) async {
    final response = await dio.get<List<int>>(
      '/ventas/proyeccion/export/excel',
      queryParameters: {
        'anioObjetivo': anioObjetivo,
        if (suc.trim().isNotEmpty) 'suc': suc.trim(),
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }

  Future<VentasMatriz> fetchMatrizClientes(VentasFiltros filtros) async {
    final response = await dio.get(
      '/ventas/matriz-clientes',
      queryParameters: {
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.cliente.trim().isNotEmpty)
          'cliente': filtros.cliente.trim(),
        if (filtros.clienteId.trim().isNotEmpty)
          'clienteId': filtros.clienteId.trim(),
        if (filtros.producto.trim().isNotEmpty)
          'producto': filtros.producto.trim(),
        if (filtros.productoId.trim().isNotEmpty)
          'productoId': filtros.productoId.trim(),
        'granularidad': filtros.granularidad,
        if (filtros.compararAnios.trim().isNotEmpty)
          'compararAnios': filtros.compararAnios.trim(),
        if (filtros.periodos.trim().isNotEmpty)
          'periodos': filtros.periodos.trim(),
        if (filtros.excluirMeses.trim().isNotEmpty)
          'excluirMeses': filtros.excluirMeses.trim(),
      },
    );
    final data = response.data;
    return VentasMatriz.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<VentasMatrizProductos> fetchMatrizProductos(
    VentasFiltros filtros,
  ) async {
    final response = await dio.get(
      '/ventas/matriz-productos',
      queryParameters: {
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.cliente.trim().isNotEmpty)
          'cliente': filtros.cliente.trim(),
        if (filtros.clienteId.trim().isNotEmpty)
          'clienteId': filtros.clienteId.trim(),
        if (filtros.producto.trim().isNotEmpty)
          'producto': filtros.producto.trim(),
        if (filtros.productoId.trim().isNotEmpty)
          'productoId': filtros.productoId.trim(),
        'granularidad': filtros.granularidad,
        if (filtros.compararAnios.trim().isNotEmpty)
          'compararAnios': filtros.compararAnios.trim(),
        if (filtros.periodos.trim().isNotEmpty)
          'periodos': filtros.periodos.trim(),
        if (filtros.excluirMeses.trim().isNotEmpty)
          'excluirMeses': filtros.excluirMeses.trim(),
      },
    );
    final data = response.data;
    return VentasMatrizProductos.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<VentasRendimientoProductos> fetchRendimientoProductos(VentasFiltros filtros) async {
    final response = await dio.get(
      '/ventas/rendimiento-productos',
      queryParameters: {
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.producto.trim().isNotEmpty) 'producto': filtros.producto.trim(),
        if (filtros.productoId.trim().isNotEmpty) 'productoId': filtros.productoId.trim(),
      },
    );
    final data = response.data;
    return VentasRendimientoProductos.fromJson(data is Map ? Map<String, dynamic>.from(data) : const {});
  }

  Future<List<VentasClienteMes>> fetchClientes(VentasFiltros filtros) async {
    final response = await dio.get(
      '/ventas/clientes',
      queryParameters: {
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
        if (filtros.cliente.trim().isNotEmpty)
          'cliente': filtros.cliente.trim(),
      },
    );
    final data = response.data;
    final rows = data is Map ? data['clientes'] : null;
    return (rows is List ? rows : const [])
        .whereType<Map>()
        .map((e) => VentasClienteMes.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  Future<VentasRiesgoClientes> fetchRiesgoClientes(
    VentasFiltros filtros,
  ) async {
    final response = await dio.get(
      '/ventas/riesgo-clientes',
      queryParameters: {
        'desde': _formatDate(filtros.desde),
        'hasta': _formatDate(filtros.hasta),
        if (filtros.suc.trim().isNotEmpty) 'suc': filtros.suc.trim(),
      },
    );
    final data = response.data;
    return VentasRiesgoClientes.fromJson(
      data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  Future<List<VentasClienteOpcion>> searchClientes(
    String query, {
    String suc = '',
  }) async {
    final response = await dio.get(
      '/ventas/catalogos/clientes',
      queryParameters: {'q': query, if (suc.isNotEmpty) 'suc': suc},
    );
    final rows = response.data is Map ? response.data['clientes'] : null;
    return (rows is List ? rows : const [])
        .whereType<Map>()
        .map((e) => VentasClienteOpcion.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  Future<List<VentasProductoOpcion>> searchProductos(
    String query, {
    String suc = '',
  }) async {
    final response = await dio.get(
      '/ventas/catalogos/productos',
      queryParameters: {'q': query, if (suc.isNotEmpty) 'suc': suc},
    );
    final rows = response.data is Map ? response.data['productos'] : null;
    return (rows is List ? rows : const [])
        .whereType<Map>()
        .map((e) => VentasProductoOpcion.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  String _formatDate(DateTime value) {
    final date = DateTime(value.year, value.month, value.day);
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
