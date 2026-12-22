import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Respaldo del layout retirado del bloque ORDS en tickets de pago.
/// Este archivo queda listo para reusar en un futuro modulo de taller.
class TallerEtiquetaOrdLegacy {
  const TallerEtiquetaOrdLegacy({
    required this.ord,
    this.description,
    this.tipo,
    this.clientNumber,
    this.clientName,
    this.fcns,
    this.deliveryDate,
    this.deliveryTime,
    this.comment,
    this.details = const [],
  });

  final String ord;
  final String? description;
  final String? tipo;
  final String? clientNumber;
  final String? clientName;
  final String? fcns;
  final String? deliveryDate;
  final String? deliveryTime;
  final String? comment;
  final List<TallerEtiquetaOrdLegacyDetail> details;
}

class TallerEtiquetaOrdLegacyDetail {
  const TallerEtiquetaOrdLegacyDetail({this.job, this.esf, this.cil, this.eje});

  final String? job;
  final String? esf;
  final String? cil;
  final String? eje;
}

List<pw.Widget> buildTicketOrdsLegacySection({
  required List<TallerEtiquetaOrdLegacy> ords,
  required double widthMm,
  required double baseFontSize,
  required double smallFontSize,
  String emptyMessage = 'Sin ORDs ligadas',
  bool showSectionTitle = true,
}) {
  final widgets = <pw.Widget>[
    if (showSectionTitle)
      pw.Text(
        'ORDS',
        style: pw.TextStyle(
          fontSize: baseFontSize,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
  ];

  if (ords.isEmpty) {
    widgets.add(
      pw.Text(emptyMessage, style: pw.TextStyle(fontSize: smallFontSize)),
    );
    return widgets;
  }

  widgets.addAll(
    ords.map((ord) {
      final ordDesc = (ord.description ?? '').trim();
      final ordTipo = (ord.tipo ?? '').trim();
      final clientNumber = (ord.clientNumber ?? '').trim();
      final clientName = (ord.clientName ?? '').trim();
      final fcns = _formatLabelDate(ord.fcns);
      final deliveryDate = _formatLabelDate(ord.deliveryDate);
      final deliveryTime = _formatDeliveryTime(ord.deliveryTime);
      final comment = (ord.comment ?? '').trim();
      final qrData = _sanitizeQrData(ord.ord);
      final qrSide = _resolveQrSidePt(widthMm);
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (qrData.isNotEmpty)
                pw.Container(
                  margin: pw.EdgeInsets.only(
                    left: _mmToPt(1.8),
                    right: _mmToPt(3.2),
                  ),
                  width: qrSide,
                  height: qrSide,
                  alignment: pw.Alignment.topLeft,
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: qrData,
                    drawText: false,
                  ),
                ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'ORD: ${ord.ord}',
                      style: pw.TextStyle(
                        fontSize: baseFontSize + 0.6,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (ordDesc.isNotEmpty)
                      pw.Text(
                        ordDesc,
                        style: pw.TextStyle(fontSize: baseFontSize - 0.2),
                        maxLines: 1,
                      ),
                    if (ordTipo.isNotEmpty)
                      pw.Text(
                        'TIPO: $ordTipo',
                        style: pw.TextStyle(fontSize: baseFontSize - 0.2),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (clientNumber.isNotEmpty || clientName.isNotEmpty)
            _buildClientRow(
              clientNumber: clientNumber,
              clientName: clientName,
              fontSize: smallFontSize + 1.8,
            ),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 7,
                child: _buildOrdDetailsTable(
                  details: ord.details,
                  smallFontSize: smallFontSize - 0.2,
                ),
              ),
              pw.SizedBox(width: 4),
              pw.Expanded(
                flex: 4,
                child: _buildDateTimePanel(
                  fcns: fcns,
                  deliveryDate: deliveryDate,
                  deliveryTime: deliveryTime,
                  smallFontSize: smallFontSize - 0.1,
                ),
              ),
            ],
          ),
          _buildCommentBox(comment: comment, smallFontSize: smallFontSize),
        ],
      );
    }),
  );

  return widgets;
}

const List<String> _legacyJobDisplayOrder = <String>['OD', 'OI', 'ADD'];

String _formatDeliveryTime(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return '-';

  final match = RegExp(
    r'(\d{1,2}):(\d{2})(?::\d{2}(?:\.\d+)?)?\s*(AM|PM)?',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return text;

  final hour = int.tryParse(match.group(1) ?? '');
  final minute = int.tryParse(match.group(2) ?? '');
  if (hour == null || minute == null || minute > 59) return text;

  final period = match.group(3)?.toUpperCase();
  if (period != null && (hour < 1 || hour > 12)) return text;
  if (period == null && hour > 23) return text;
  final hour24 = period == null
      ? hour
      : (hour % 12) + (period == 'PM' ? 12 : 0);
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final amPm = hour24 >= 12 ? 'PM' : 'AM';
  return '$hour12:${minute.toString().padLeft(2, '0')} $amPm';
}

String _formatLabelDate(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return '';

  final parsed = DateTime.tryParse(text);
  if (parsed != null) {
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    return '$day/$month/${parsed.year.toString().padLeft(4, '0')}';
  }

  final dayFirst = RegExp(
    r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$',
  ).firstMatch(text);
  if (dayFirst != null) {
    final day = int.tryParse(dayFirst.group(1)!);
    final month = int.tryParse(dayFirst.group(2)!);
    final year = dayFirst.group(3)!;
    if (day != null && day <= 31 && month != null && month <= 12) {
      return '${day.toString().padLeft(2, '0')}/${month.toString().padLeft(2, '0')}/$year';
    }
  }

  return text;
}

int _legacyJobSortWeight(String? value) {
  final normalized = (value ?? '').trim().toUpperCase();
  final index = _legacyJobDisplayOrder.indexOf(normalized);
  return index >= 0 ? index : _legacyJobDisplayOrder.length;
}

double _mmToPt(double mm) => mm * PdfPageFormat.mm;

double _resolveQrSidePt(double widthMm) {
  final mm = widthMm <= 58 ? 10.0 : (widthMm <= 76 ? 12.0 : 16.0);
  return _mmToPt(mm);
}

String _sanitizeQrData(String value) {
  final raw = value.trim();
  return raw.isEmpty ? '' : raw;
}

pw.Widget _buildOrdDetailsTable({
  required List<TallerEtiquetaOrdLegacyDetail> details,
  required double smallFontSize,
}) {
  final knownRows = <String, List<String>>{};
  final extraRows = <List<String>>[];

  for (final detail in details) {
    final job = (detail.job ?? '').trim().toUpperCase();
    final row = <String>[
      job,
      (detail.esf ?? '').trim(),
      (detail.cil ?? '').trim(),
      (detail.eje ?? '').trim(),
    ];
    if (_legacyJobDisplayOrder.contains(job) && !knownRows.containsKey(job)) {
      knownRows[job] = row;
    } else {
      extraRows.add(row);
    }
  }

  extraRows.sort((a, b) {
    final byJob = _legacyJobSortWeight(
      a[0],
    ).compareTo(_legacyJobSortWeight(b[0]));
    if (byJob != 0) return byJob;
    return a[0].compareTo(b[0]);
  });

  final rows = <List<String>>[
    for (final job in _legacyJobDisplayOrder)
      knownRows[job] ?? <String>[job, '', '', ''],
    ...extraRows,
  ];

  pw.Widget cell(String text, {required bool header}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 0.2, horizontal: 0.4),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: smallFontSize + 1.8,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 0.2, bottom: 0.4),
    child: pw.Table(
      border: null,
      columnWidths: const {
        0: pw.FlexColumnWidth(1.0),
        1: pw.FlexColumnWidth(1.2),
        2: pw.FlexColumnWidth(1.2),
        3: pw.FlexColumnWidth(1.2),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            cell('JOB', header: true),
            cell('ESF', header: true),
            cell('CIL', header: true),
            cell('EJE', header: true),
          ],
        ),
        ...rows.map(
          (row) => pw.TableRow(
            children: [
              cell(row[0], header: false),
              cell(row[1], header: false),
              cell(row[2], header: false),
              cell(row[3], header: false),
            ],
          ),
        ),
      ],
    ),
  );
}

pw.Widget _buildClientRow({
  required String clientNumber,
  required String clientName,
  required double fontSize,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 0.4),
    child: pw.Container(
      width: double.infinity,
      color: PdfColors.grey100,
      padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 0.8),
      child: pw.Text(
        [
          clientNumber,
          clientName,
        ].where((value) => value.trim().isNotEmpty).join(' '),
        style: pw.TextStyle(fontSize: fontSize, fontWeight: pw.FontWeight.bold),
        maxLines: 1,
      ),
    ),
  );
}

pw.Widget _buildDateTimePanel({
  required String fcns,
  required String deliveryDate,
  required String deliveryTime,
  required double smallFontSize,
}) {
  pw.Widget box(String title, String value) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            color: PdfColors.grey700,
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 1,
              vertical: 0.8,
            ),
            child: pw.Text(
              title,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: smallFontSize,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Container(
            color: PdfColors.grey100,
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 1,
              vertical: 1.2,
            ),
            child: pw.Text(
              value.trim().isEmpty ? '-' : value.trim(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: smallFontSize + 0.1),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 0.4),
    child: pw.Column(
      children: [
        box('FCNS', fcns),
        box('FCNTE', deliveryDate),
        box('HR_ENT', deliveryTime),
      ],
    ),
  );
}

pw.Widget _buildCommentBox({
  required String comment,
  required double smallFontSize,
}) {
  final content = comment.trim().isEmpty ? 'SIN COMENTARIO' : comment.trim();
  final detailFontSize = smallFontSize + 1.8;
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 0.4),
    child: pw.Container(
      width: double.infinity,
      height: _mmToPt(10),
      padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 0.6),
      child: pw.Text(
        'COMENTARIO: $content',
        style: pw.TextStyle(
          fontSize: detailFontSize,
          fontWeight: pw.FontWeight.bold,
        ),
        maxLines: 2,
      ),
    ),
  );
}
