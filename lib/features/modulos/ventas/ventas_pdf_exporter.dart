import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'ventas_models.dart';
import 'ventas_formatters.dart';

typedef VentasPdfProgress = void Function(double progress, String message);

String _sucursalLabel(String? value) {
  final normalized = (value ?? '').trim().toUpperCase();
  return normalized == 'CORDOBA' ? 'Córdoba' : value ?? '';
}

class VentasPdfExporter {
  static Future<Uint8List> general({
    required VentasResumen resumen,
    required VentasFiltros filtros,
    VentasPdfProgress? onProgress,
  }) async {
    onProgress?.call(.10, 'Preparando resumen');
    await Future<void>.delayed(Duration.zero);
    final doc = pw.Document();
    onProgress?.call(.55, 'Construyendo páginas');
    await Future<void>.delayed(Duration.zero);
    doc.addPage(
      _page(
        title: 'Reporte general de ventas',
        filtros: filtros,
        sections: [
          ..._section(
            'Indicadores',
            const ['INDICADOR', 'VALOR'],
            [
              ['Venta bruta', _money(resumen.ventaBruta)],
              ['Devoluciones', _money(resumen.devoluciones)],
              ['Venta neta', _money(resumen.ventaNeta)],
              ['Tickets', '${resumen.tickets}'],
              ['Unidades', formatVentasNumber(resumen.unidades)],
              ['Clientes', '${resumen.clientes}'],
              ['Ticket promedio', _money(resumen.ticketPromedio)],
            ],
          ),
          ..._section(
            'Resumen por sucursal',
            const ['SUCURSAL', 'NOMBRE', 'VENTA NETA', 'TICKETS'],
            resumen.sucursales
                .map(
                  (row) => [
                    _sucursalLabel(row.suc),
                    row.nombre ?? '',
                    _money(row.ventaNeta),
                    '${row.tickets}',
                  ],
                )
                .toList(),
          ),
          ..._section(
            'Productos estrella',
            const ['ARTÍCULO', 'PRODUCTO', 'UNIDADES', 'VENTA NETA'],
            resumen.productos
                .map(
                  (row) => [
                    row.art ?? row.upc ?? '',
                    row.descripcion ?? 'Sin descripción',
                    formatVentasNumber(row.unidades),
                    _money(row.ventaNeta),
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );
    onProgress?.call(.85, 'Guardando PDF');
    final bytes = await doc.save();
    onProgress?.call(1, 'PDF listo');
    return bytes;
  }

  static Future<Uint8List> clientes({
    required VentasMatriz matriz,
    required VentasFiltros filtros,
    VentasPdfProgress? onProgress,
  }) async {
    onProgress?.call(.05, 'Preparando clientes');
    await Future<void>.delayed(Duration.zero);
    final doc = pw.Document();
    final headers = [
      'CLIENT ID',
      'CLIENTE',
      'SUCURSAL',
      ...matriz.columnas.map((column) => column.label),
      'TOTAL',
    ];
    final rows = <List<String>>[];
    for (var index = 0; index < matriz.filas.length; index++) {
      final row = matriz.filas[index];
      rows.add([
        row.idc ?? '',
        row.cliente,
        _sucursalLabel(row.suc),
        ...matriz.columnas.map(
          (column) => _money(row.valores[column.key] ?? 0),
        ),
        _money(row.total),
      ]);
      if (index % 50 == 0 || index == matriz.filas.length - 1) {
        onProgress?.call(
          .05 + (.40 * (index + 1) / matriz.filas.length),
          'Preparando clientes ${index + 1}/${matriz.filas.length}',
        );
        await Future<void>.delayed(Duration.zero);
      }
    }
    rows.add([
      '',
      'TOTAL MES',
      '',
      ...matriz.columnas.map(
        (column) => _money(_total(matriz.filas, column.key)),
      ),
      _money(matriz.filas.fold(0, (sum, row) => sum + row.total)),
    ]);
    onProgress?.call(.55, 'Construyendo páginas');
    await Future<void>.delayed(Duration.zero);
    doc.addPage(
      _page(
        title: 'Ventas por cliente',
        filtros: filtros,
        sections: [..._section('Matriz de ventas por cliente', headers, rows)],
      ),
    );
    onProgress?.call(.85, 'Guardando PDF');
    final bytes = await doc.save();
    onProgress?.call(1, 'PDF listo');
    return bytes;
  }

  static Future<Uint8List> productos({
    required VentasMatrizProductos matriz,
    required VentasFiltros filtros,
    VentasPdfProgress? onProgress,
  }) async {
    onProgress?.call(.05, 'Preparando productos');
    await Future<void>.delayed(Duration.zero);
    final doc = pw.Document();
    final headers = [
      'ARTÍCULO',
      'PRODUCTO',
      'SUCURSAL',
      ...matriz.columnas.map((column) => column.label),
      'TOTAL VENTA',
      'TOTAL UNIDADES',
    ];
    final rows = <List<String>>[];
    for (var index = 0; index < matriz.filas.length; index++) {
      final row = matriz.filas[index];
      rows.add([
        row.art ?? row.upc ?? '',
        row.producto,
        _sucursalLabel(row.suc),
        ...matriz.columnas.map(
          (column) => _money(row.valores[column.key] ?? 0),
        ),
        _money(row.totalVenta),
        formatVentasNumber(row.totalUnidades),
      ]);
      if (index % 50 == 0 || index == matriz.filas.length - 1) {
        onProgress?.call(
          .05 + (.40 * (index + 1) / matriz.filas.length),
          'Preparando productos ${index + 1}/${matriz.filas.length}',
        );
        await Future<void>.delayed(Duration.zero);
      }
    }
    rows.add([
      '',
      'TOTAL PRODUCTOS',
      '',
      ...matriz.columnas.map(
        (column) => _money(_totalProductos(matriz.filas, column.key)),
      ),
      _money(matriz.filas.fold(0, (sum, row) => sum + row.totalVenta)),
      formatVentasNumber(
        matriz.filas.fold<double>(0, (sum, row) => sum + row.totalUnidades),
      ),
    ]);
    onProgress?.call(.55, 'Construyendo páginas');
    await Future<void>.delayed(Duration.zero);
    doc.addPage(
      _page(
        title: 'Ventas por producto',
        filtros: filtros,
        sections: [..._section('Matriz de ventas por producto', headers, rows)],
      ),
    );
    onProgress?.call(.85, 'Guardando PDF');
    final bytes = await doc.save();
    onProgress?.call(1, 'PDF listo');
    return bytes;
  }

  static pw.Page _page({
    required String title,
    required VentasFiltros filtros,
    required List<pw.Widget> sections,
  }) {
    return pw.MultiPage(
      pageFormat: PdfPageFormat.a3.landscape,
      // Las matrices pueden contener cientos o miles de filas. El límite
      // predeterminado de 20 páginas provoca TooManyPagesException.
      maxPages: 5000,
      margin: const pw.EdgeInsets.all(24),
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'IOE BUSINESS',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Periodo: ${_date(filtros.desde)} a ${_date(filtros.hasta)}   |   Sucursal: ${filtros.suc.isEmpty ? 'Todas' : _sucursalLabel(filtros.suc)}${filtros.cliente.isEmpty ? '' : '   |   Cliente: ${filtros.cliente}'}',
          ),
          pw.Divider(),
        ],
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Página ${context.pageNumber} de ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8),
        ),
      ),
      build: (context) => sections,
    );
  }

  static List<pw.Widget> _section(
    String title,
    List<String> headers,
    List<List<String>> rows,
  ) {
    return [
      pw.Text(
        title,
        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),
      // Keep the table as a direct MultiPage child so it can split across pages.
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows.isEmpty ? [List.filled(headers.length, '-')] : rows,
        headerStyle: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
        cellStyle: const pw.TextStyle(fontSize: 7),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
        rowDecoration: const pw.BoxDecoration(color: PdfColors.white),
        border: pw.TableBorder.all(color: PdfColors.grey400, width: .3),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      ),
      pw.SizedBox(height: 12),
    ];
  }

  static double _total(List<VentasMatrizFila> rows, String key) =>
      rows.fold(0, (sum, row) => sum + (row.valores[key] ?? 0));
  static double _totalProductos(List<VentasProductoMatriz> rows, String key) =>
      rows.fold(0, (sum, row) => sum + (row.valores[key] ?? 0));
  static String _money(double value) => formatVentasMoney(value);
  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
