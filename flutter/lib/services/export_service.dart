import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/calibration_models.dart';

const _accent = Color(0xFF00D4FF);
const _surface = Color(0xFF12121A);

/// Bottom sheet offering PDF certificate / CSV export for a record.
void showExportSheet(BuildContext context, CalibrationRecord r) {
  showModalBottomSheet(
    context: context,
    backgroundColor: _surface,
    builder: (_) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Export calibration record',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined, color: _accent),
            title: const Text('PDF certificate'),
            subtitle: const Text('Print-ready, share or email'),
            onTap: () async {
              Navigator.pop(context);
              await sharePdfCertificate(r);
            },
          ),
          ListTile(
            leading: const Icon(Icons.grid_on_outlined, color: _accent),
            title: const Text('CSV data'),
            subtitle: const Text('Calibration points as a spreadsheet'),
            onTap: () async {
              Navigator.pop(context);
              await shareCsv(r);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
String _date(DateTime? d) => d == null ? '—' : DateFormat('yyyy-MM-dd').format(d);

// ---------------------------------------------------------------- CSV

String buildCsv(CalibrationRecord r) {
  String esc(Object? v) {
    final s = (v ?? '').toString();
    return s.contains(',') || s.contains('"') || s.contains('\n')
        ? '"${s.replaceAll('"', '""')}"'
        : s;
  }

  final b = StringBuffer();
  void kv(String k, Object? v) => b.writeln('${esc(k)},${esc(v)}');

  kv('Tag', r.tag);
  kv('Description', r.description);
  kv('Location', r.location);
  kv('Manufacturer', r.manufacturer);
  kv('Model', r.model);
  kv('Serial number', r.serialNumber);
  kv('Input range', '${_fmt(r.inputLow)}..${_fmt(r.inputHigh)} ${r.inputUnit}');
  kv('Output range',
      '${_fmt(r.outputLow)}..${_fmt(r.outputHigh)} ${r.outputUnit}');
  kv('Transfer function', r.transferFunction.label);
  kv('Tolerance (% span)', _fmt(r.tolerancePctSpan));
  kv('Technician', r.technician);
  kv('Calibration date', _date(r.calDate));
  kv('Next due', _date(r.nextDueDate));
  kv('Reference standard', r.referenceStandard);
  kv('Environment', r.environment);
  kv('Result', r.passed == null ? '—' : (r.passed! ? 'PASS' : 'FAIL'));
  b.writeln();
  b.writeln('Percent,Input,Ideal,As-Found,Found Err%,As-Left,Left Err%,Pass');
  for (final p in r.points) {
    final fErr = r.errorPctSpan(p.percent, p.asFound);
    final lErr = r.errorPctSpan(p.percent, p.asLeft);
    final ok = lErr == null ? '' : (lErr.abs() <= r.tolerancePctSpan ? 'PASS' : 'FAIL');
    b.writeln([
      _fmt(p.percent),
      _fmt(r.inputAt(p.percent)),
      r.idealOutputAt(p.percent).toStringAsFixed(4),
      p.asFound ?? '',
      fErr?.toStringAsFixed(3) ?? '',
      p.asLeft ?? '',
      lErr?.toStringAsFixed(3) ?? '',
      ok,
    ].map(esc).join(','));
  }
  if (r.notes.isNotEmpty) {
    b.writeln();
    kv('Notes', r.notes);
  }
  return b.toString();
}

Future<void> shareCsv(CalibrationRecord r) async {
  final dir = await getTemporaryDirectory();
  final name = (r.tag.isEmpty ? 'calibration' : r.tag).replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'), '_');
  final file = File('${dir.path}/$name.csv');
  await file.writeAsString(buildCsv(r));
  await Share.shareXFiles([XFile(file.path)],
      subject: 'Calibration data — ${r.tag}');
}

// ---------------------------------------------------------------- PDF

Future<void> sharePdfCertificate(CalibrationRecord r) async {
  final bytes = await buildPdf(r);
  final name = (r.tag.isEmpty ? 'certificate' : r.tag).replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'), '_');
  await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
}

Future<Uint8List> buildPdf(CalibrationRecord r) async {
  final doc = pw.Document();
  final passed = r.passed;

  pw.Widget kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(children: [
          pw.SizedBox(
            width: 110,
            child: pw.Text(k,
                style: pw.TextStyle(
                    fontSize: 9, color: PdfColors.grey700)),
          ),
          pw.Expanded(
              child: pw.Text(v.isEmpty ? '—' : v,
                  style: const pw.TextStyle(fontSize: 9))),
        ]),
      );

  final pointRows = <List<String>>[
    ['%', 'Input', 'Ideal', 'As-Found', 'Err%', 'As-Left', 'Err%', 'Pass'],
    for (final p in r.points)
      [
        _fmt(p.percent),
        _fmt(r.inputAt(p.percent)),
        r.idealOutputAt(p.percent).toStringAsFixed(3),
        p.asFound?.toString() ?? '—',
        r.errorPctSpan(p.percent, p.asFound)?.toStringAsFixed(2) ?? '—',
        p.asLeft?.toString() ?? '—',
        r.errorPctSpan(p.percent, p.asLeft)?.toStringAsFixed(2) ?? '—',
        () {
          final e = r.errorPctSpan(p.percent, p.asLeft);
          if (e == null) return '—';
          return e.abs() <= r.tolerancePctSpan ? 'PASS' : 'FAIL';
        }(),
      ],
  ];

  // Pre-load photos (sync read is fine for a handful of images).
  final photoImages = <(String, pw.ImageProvider)>[];
  for (final ph in r.photos) {
    try {
      final f = File(ph.path);
      if (await f.exists()) {
        photoImages.add((ph.caption, pw.MemoryImage(await f.readAsBytes())));
      }
    } catch (_) {/* skip unreadable */}
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => [
        // Header
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Calibration Certificate',
                  style: pw.TextStyle(
                      fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.Text(r.tag.isEmpty ? '(untagged)' : r.tag,
                  style: pw.TextStyle(
                      fontSize: 12, color: PdfColors.blue700)),
            ]),
            if (passed != null)
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: passed ? PdfColors.green100 : PdfColors.red100,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Text(passed ? 'PASS' : 'FAIL',
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        color:
                            passed ? PdfColors.green800 : PdfColors.red800)),
              ),
          ],
        ),
        pw.Divider(),
        // Two-column info
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(children: [
                kv('Description', r.description),
                kv('Location', r.location),
                kv('Manufacturer', r.manufacturer),
                kv('Model', r.model),
                kv('Serial No.', r.serialNumber),
              ]),
            ),
            pw.SizedBox(width: 16),
            pw.Expanded(
              child: pw.Column(children: [
                kv('Input range',
                    '${_fmt(r.inputLow)} .. ${_fmt(r.inputHigh)} ${r.inputUnit}'),
                kv('Output range',
                    '${_fmt(r.outputLow)} .. ${_fmt(r.outputHigh)} ${r.outputUnit}'),
                kv('Transfer', r.transferFunction.label),
                kv('Tolerance', '± ${_fmt(r.tolerancePctSpan)} % span'),
                kv('Reference', r.referenceStandard),
              ]),
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text('Calibration points',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          data: pointRows,
          headerStyle: pw.TextStyle(
              fontSize: 8, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headerDecoration:
              const pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignment: pw.Alignment.center,
        ),
        pw.SizedBox(height: 16),
        if (photoImages.isNotEmpty) ...[
          pw.Text('Photos',
              style:
                  pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: photoImages
                .map((e) => pw.Column(children: [
                      pw.Image(e.$2, width: 120, height: 120,
                          fit: pw.BoxFit.cover),
                      pw.Text(e.$1, style: const pw.TextStyle(fontSize: 8)),
                    ]))
                .toList(),
          ),
          pw.SizedBox(height: 16),
        ],
        if (r.notes.isNotEmpty) ...[
          pw.Text('Notes: ${r.notes}',
              style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 16),
        ],
        // Footer: technician + dates + signatures
        pw.Row(
          children: [
            pw.Expanded(child: kv('Technician', r.technician)),
            pw.Expanded(child: kv('Cal date', _date(r.calDate))),
            pw.Expanded(child: kv('Next due', _date(r.nextDueDate))),
          ],
        ),
        if (r.environment.isNotEmpty) kv('Environment', r.environment),
        pw.SizedBox(height: 28),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _sigLine('Calibrated by'),
            _sigLine('Reviewed by'),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          'Generated by Calibration Calculator on ${_date(DateTime.now())}',
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
        ),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _sigLine(String label) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(width: 180, height: 1, color: PdfColors.grey600),
        pw.SizedBox(height: 2),
        pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
      ],
    );
