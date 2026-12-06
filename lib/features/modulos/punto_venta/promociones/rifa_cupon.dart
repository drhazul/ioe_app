import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Datos ya emitidos por el backend; generar PDF nunca crea folios.
class RifaCupon {
  RifaCupon({
    required this.promocion,
    required this.descripcion,
    required this.sucursal,
    required this.fechaComercial,
    required this.idfol,
    required this.idPromocion,
    required List<BigInt> folios,
  }) : folios = List.unmodifiable(folios) {
    if (idPromocion <= 0 ||
        folios.isEmpty ||
        folios.any((x) => x <= BigInt.zero)) {
      throw ArgumentError('La promoción y los folios deben ser válidos');
    }
    if (folios.toSet().length != folios.length) {
      throw ArgumentError('Los folios no pueden repetirse');
    }
  }

  final String promocion;
  final String descripcion;
  final String sucursal;
  final String fechaComercial;
  final String idfol;
  final int idPromocion;
  final List<BigInt> folios;

  factory RifaCupon.fromJson(Map<String, dynamic> json) => RifaCupon(
    promocion: json['promocion']?.toString() ?? '',
    descripcion: json['descripcion']?.toString() ?? '',
    sucursal: json['sucursal']?.toString() ?? '',
    fechaComercial: json['fechaComercial']?.toString() ?? '',
    idfol: json['idfol']?.toString() ?? '',
    idPromocion: int.parse(json['idPromocion'].toString()),
    folios: (json['folios'] as List)
        .map((x) => BigInt.parse(x.toString()))
        .toList(),
  );

  /// Ordena sin modificar entrada; no transforma huecos en rangos falsos.
  List<String> get lineasFolios {
    final ordenados = [...folios]..sort();
    final consecutivos = List.generate(
      ordenados.length - 1,
      (i) => i,
    ).every((i) => ordenados[i + 1] == ordenados[i] + BigInt.one);
    String etiqueta(BigInt valor) => '$idPromocion-$valor';
    if (ordenados.length == 1) return [etiqueta(ordenados.first)];
    if (consecutivos) {
      return [
        'Del: ${etiqueta(ordenados.first)}',
        'Al:  ${etiqueta(ordenados.last)}',
      ];
    }
    return ordenados.map(etiqueta).toList(growable: false);
  }
}

/// Solicita impresión una vez por cupón devuelto por el cierre confirmado.
Future<bool> imprimirCuponesRifa(
  List<RifaCupon> cupones, {
  double anchoMm = 80,
}) async {
  for (final cupon in cupones) {
    final bytes = await crearPdfCuponRifa(cupon, anchoMm: anchoMm);
    final aceptado = await Printing.layoutPdf(
      name: 'Cupón de rifa',
      onLayout: (_) async => bytes,
    );
    if (!aceptado) return false;
  }
  return true;
}

/// Produce un PDF térmico con texto completo; impresión y autorización son externas.
Future<Uint8List> crearPdfCuponRifa(
  RifaCupon cupon, {
  double anchoMm = 80,
}) async {
  if (anchoMm != 58 && anchoMm != 80) {
    throw ArgumentError('Ancho de papel no soportado');
  }
  final doc = pw.Document();
  final normal = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Roboto-Medium.ttf'),
  );
  final format = PdfPageFormat(
    anchoMm * PdfPageFormat.mm,
    210 * PdfPageFormat.mm,
  );
  final estilo = pw.TextStyle(font: normal, fontSize: anchoMm == 58 ? 8 : 9);
  doc.addPage(
    pw.MultiPage(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(6),
      maxPages: 200,
      build: (_) => [
        pw.Center(
          child: pw.Text(
            'CUPÓN DE PARTICIPACIÓN',
            style: pw.TextStyle(
              font: bold,
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Divider(),
        pw.Text('Promoción: ${cupon.promocion}', style: estilo),
        pw.Text('Sucursal: ${cupon.sucursal}', style: estilo),
        pw.Text('Fecha: ${cupon.fechaComercial}', style: estilo),
        pw.Text('Transacción: ${cupon.idfol}', style: estilo),
        pw.Divider(),
        for (final bloque in _bloquesDescripcion(cupon.descripcion))
          pw.Text(bloque, style: estilo),
        pw.SizedBox(height: 8),
        pw.Text('Folios participantes: ${cupon.folios.length}', style: estilo),
        for (final linea in cupon.lineasFolios) pw.Text(linea, style: estilo),
        pw.Divider(),
        pw.Text('Conserva este cupón.', style: estilo),
      ],
    ),
  );
  return doc.save();
}

List<String> _bloquesDescripcion(String texto) {
  if (texto.trim().isEmpty) return const [];
  final caracteres = texto.runes.toList(growable: false);
  final bloques = <String>[];
  var inicio = 0;
  while (inicio < caracteres.length) {
    var fin = (inicio + 200).clamp(0, caracteres.length);
    if (fin < caracteres.length) {
      for (var i = fin - 1; i > inicio + 100; i--) {
        if (caracteres[i] == 32 || caracteres[i] == 10) {
          fin = i + 1;
          break;
        }
      }
    }
    bloques.add(String.fromCharCodes(caracteres.sublist(inicio, fin)));
    inicio = fin;
  }
  return bloques;
}
