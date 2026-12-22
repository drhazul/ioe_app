import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;

import 'ventas_models.dart';

String _sucursalLabel(String? value) {
  final normalized = (value ?? '').trim().toUpperCase();
  return normalized == 'CORDOBA' ? 'Córdoba' : value ?? '';
}

class VentasExcelExporter {
  static const _moneyFormat = r'$#,##0.00;-$#,##0.00';

  static Uint8List clientes({
    required VentasMatriz matriz,
    required VentasFiltros filtros,
  }) {
    final excel = xls.Excel.createExcel();
    _removeDefault(excel);
    final resumen = excel['Resumen'];
    _writeSummary(
      resumen,
      'Reporte de ventas por cliente',
      filtros,
      'Clientes',
      matriz.filas.length,
      matriz.filas.fold<double>(0, (sum, row) => sum + row.total),
    );
    final sheet = excel['Ventas por cliente'];
    final headers = [
      'CLIENT ID',
      'CLIENTE',
      'SUCURSAL',
      ...matriz.columnas.map((column) => column.label),
      'TOTAL',
    ];
    _writeTable(
      sheet,
      'Ventas por cliente',
      headers,
      [
        ...matriz.filas.map(
          (row) => [
            row.idc ?? '',
            row.cliente,
            _sucursalLabel(row.suc),
            ...matriz.columnas.map((column) => row.valores[column.key] ?? 0),
            row.total,
          ],
        ),
        [
          '',
          'TOTAL MES',
          '',
          ...matriz.columnas.map(
            (column) => matriz.filas.fold<double>(
              0,
              (sum, row) => sum + (row.valores[column.key] ?? 0),
            ),
          ),
          matriz.filas.fold<double>(0, (sum, row) => sum + row.total),
        ],
      ],
      currencyColumns: [for (var i = 3; i < headers.length; i++) i],
    );
    excel.setDefaultSheet('Resumen');
    return Uint8List.fromList(excel.encode() ?? <int>[]);
  }

  static Uint8List productos({
    required VentasMatrizProductos matriz,
    required VentasFiltros filtros,
  }) {
    final excel = xls.Excel.createExcel();
    _removeDefault(excel);
    final total = matriz.filas.fold<double>(
      0,
      (sum, row) => sum + row.totalVenta,
    );
    final resumen = excel['Resumen'];
    _writeSummary(
      resumen,
      'Reporte de ventas por producto',
      filtros,
      'Productos',
      matriz.filas.length,
      total,
    );
    final sheet = excel['Ventas por producto'];
    final headers = [
      'ARTÍCULO',
      'PRODUCTO',
      'SUCURSAL',
      ...matriz.columnas.map((column) => column.label),
      'TOTAL VENTA',
      'TOTAL UNIDADES',
    ];
    _writeTable(
      sheet,
      'Ventas por producto',
      headers,
      [
        ...matriz.filas.map(
          (row) => [
            row.art ?? row.upc ?? '',
            row.producto,
            _sucursalLabel(row.suc),
            ...matriz.columnas.map((column) => row.valores[column.key] ?? 0),
            row.totalVenta,
            row.totalUnidades,
          ],
        ),
        [
          '',
          'TOTAL PRODUCTOS',
          '',
          ...matriz.columnas.map(
            (column) => matriz.filas.fold<double>(
              0,
              (sum, row) => sum + (row.valores[column.key] ?? 0),
            ),
          ),
          total,
          matriz.filas.fold<double>(0, (sum, row) => sum + row.totalUnidades),
        ],
      ],
      currencyColumns: [for (var i = 3; i < headers.length - 1; i++) i],
    );
    final stars = excel['Productos estrella'];
    final top = [...matriz.filas]
      ..sort((a, b) => b.totalVenta.compareTo(a.totalVenta));
    _writeTable(
      stars,
      'Productos estrella',
      ['RANKING', 'ARTÍCULO', 'PRODUCTO', 'SUCURSAL', 'VENTA NETA', 'UNIDADES'],
      [
        ...top.take(20).toList().asMap().entries.map((entry) {
          final row = entry.value;
          return [
            entry.key + 1,
            row.art ?? row.upc ?? '',
            row.producto,
            _sucursalLabel(row.suc),
            row.totalVenta,
            row.totalUnidades,
          ];
        }),
      ],
      currencyColumns: [4],
    );
    excel.setDefaultSheet('Resumen');
    return Uint8List.fromList(excel.encode() ?? <int>[]);
  }

  static Uint8List general({
    required VentasResumen resumenData,
    required VentasFiltros filtros,
  }) {
    final excel = xls.Excel.createExcel();
    _removeDefault(excel);
    final resumen = excel['Resumen'];
    _writeSummary(
      resumen,
      'Reporte general de ventas',
      filtros,
      'Clientes',
      resumenData.clientes,
      resumenData.ventaNeta,
    );
    final sucursales = excel['Resumen por sucursal'];
    _writeTable(
      sucursales,
      'Resumen por sucursal',
      ['SUCURSAL', 'NOMBRE', 'VENTA NETA', 'TICKETS'],
      resumenData.sucursales
          .map(
            (row) => [
              _sucursalLabel(row.suc),
              row.nombre ?? '',
              row.ventaNeta,
              row.tickets,
            ],
          )
          .toList(),
      currencyColumns: [2],
    );
    final productos = excel['Productos estrella'];
    _writeTable(
      productos,
      'Productos estrella',
      ['RANKING', 'PRODUCTO', 'VENTA NETA', 'UNIDADES'],
      resumenData.productos
          .asMap()
          .entries
          .map(
            (entry) => [
              entry.key + 1,
              entry.value.descripcion ?? entry.value.art ?? '',
              entry.value.ventaNeta,
              entry.value.unidades,
            ],
          )
          .toList(),
      currencyColumns: [2],
    );
    excel.setDefaultSheet('Resumen');
    return Uint8List.fromList(excel.encode() ?? <int>[]);
  }

  static void _writeSummary(
    xls.Sheet sheet,
    String title,
    VentasFiltros filtros,
    String countLabel,
    num count,
    double total,
  ) {
    sheet.appendRow([xls.TextCellValue(title)]);
    sheet.appendRow([xls.TextCellValue('Resumen')]);
    sheet.appendRow([]);
    sheet.appendRow([
      xls.TextCellValue('Periodo'),
      xls.TextCellValue('${_date(filtros.desde)} a ${_date(filtros.hasta)}'),
    ]);
    sheet.appendRow([
      xls.TextCellValue('Sucursal'),
      xls.TextCellValue(
        filtros.suc.isEmpty ? 'Todas' : _sucursalLabel(filtros.suc),
      ),
    ]);
    sheet.appendRow([
      xls.TextCellValue('Cliente'),
      xls.TextCellValue(filtros.cliente.isEmpty ? 'Todos' : filtros.cliente),
    ]);
    sheet.appendRow([
      xls.TextCellValue('Desglose'),
      xls.TextCellValue(filtros.granularidad),
    ]);
    sheet.appendRow([
      xls.TextCellValue(countLabel),
      xls.IntCellValue(count.toInt()),
    ]);
    sheet.appendRow([
      xls.TextCellValue('Venta neta total'),
      xls.DoubleCellValue(total),
    ]);
    _styleRow(sheet, 0, 2, _titleStyle());
    _styleRow(sheet, 1, 2, _sectionStyle());
    for (var row = 3; row <= 8; row++) {
      _styleRow(sheet, row, 2, _bodyStyle());
    }
    _applyCurrency(sheet, 1, 8, 8);
  }

  static void _writeTable(
    xls.Sheet sheet,
    String title,
    List<String> headers,
    List<List<Object?>> rows, {
    int? totalRow,
    List<int> currencyColumns = const [],
  }) {
    sheet.appendRow([xls.TextCellValue(title)]);
    sheet.appendRow([xls.TextCellValue('Detalle')]);
    sheet.appendRow([]);
    sheet.appendRow(headers.map(_value).toList());
    _styleRow(sheet, 0, headers.length, _titleStyle());
    _styleRow(sheet, 1, headers.length, _sectionStyle());
    _styleRow(sheet, 3, headers.length, _headerStyle());
    for (final row in rows) {
      sheet.appendRow(row.map(_value).toList());
    }
    final totalIndex = totalRow ?? rows.length + 3;
    if (rows.isNotEmpty) {
      _styleRow(sheet, totalIndex, headers.length, _totalStyle());
    }
    for (final column in currencyColumns) {
      _applyCurrency(sheet, column, 4, totalIndex);
    }
  }

  static xls.CellValue _value(Object? value) => value is num
      ? xls.DoubleCellValue(value.toDouble())
      : xls.TextCellValue(value?.toString() ?? '');
  static void _styleRow(
    xls.Sheet sheet,
    int row,
    int columns,
    xls.CellStyle style,
  ) {
    for (var col = 0; col < columns; col++) {
      sheet
              .cell(
                xls.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
              )
              .cellStyle =
          style;
    }
  }

  static xls.CellStyle _titleStyle() => xls.CellStyle(
    bold: true,
    fontSize: 14,
    fontColorHex: xls.ExcelColor.white,
    backgroundColorHex: xls.ExcelColor.fromHexString('FF0B3D78'),
    horizontalAlign: xls.HorizontalAlign.Left,
    verticalAlign: xls.VerticalAlign.Center,
  );
  static xls.CellStyle _sectionStyle() => xls.CellStyle(
    bold: true,
    fontColorHex: xls.ExcelColor.fromHexString('FF0B3D78'),
    backgroundColorHex: xls.ExcelColor.fromHexString('FFEAF4FF'),
  );
  static xls.CellStyle _headerStyle() => xls.CellStyle(
    bold: true,
    fontColorHex: xls.ExcelColor.white,
    backgroundColorHex: xls.ExcelColor.fromHexString('FF1498C8'),
    horizontalAlign: xls.HorizontalAlign.Center,
    verticalAlign: xls.VerticalAlign.Center,
    textWrapping: xls.TextWrapping.WrapText,
  );
  static xls.CellStyle _bodyStyle() =>
      xls.CellStyle(verticalAlign: xls.VerticalAlign.Center);
  static xls.CellStyle _totalStyle() => xls.CellStyle(
    bold: true,
    backgroundColorHex: xls.ExcelColor.fromHexString('FFDFF3FB'),
  );
  static void _applyCurrency(
    xls.Sheet sheet,
    int column,
    int startRow,
    int endRow,
  ) {
    for (var row = startRow; row <= endRow; row++) {
      final cell = sheet.cell(
        xls.CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
      );
      cell.cellStyle = xls.CellStyle(
        numberFormat: xls.NumFormat.custom(formatCode: _moneyFormat),
        verticalAlign: xls.VerticalAlign.Center,
      );
    }
  }

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  static void _removeDefault(xls.Excel excel) {
    if (excel.tables.keys.any((name) => name.toLowerCase() == 'sheet1')) {
      excel.delete('Sheet1');
    }
  }
}
