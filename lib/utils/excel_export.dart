import 'dart:io';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:universal_html/html.dart' as html;

Future<void> exportExcel(List<Map<String, dynamic>> data) async {
  try {
    final excel = Excel.createExcel();
    final sheet = excel['Laporan'];

    // Header
    sheet.appendRow([
      TextCellValue('Tanggal'),
      TextCellValue('Barang'),
      TextCellValue('Konveksi / Penerima'),
      TextCellValue('Jumlah'),
      TextCellValue('Satuan'),
      TextCellValue('Warna'),
      TextCellValue('Ukuran'),
      TextCellValue('User'),
    ]);

    final df = DateFormat('dd-MM-yyyy HH:mm');

    // Data
    for (var item in data) {
      sheet.appendRow([
        TextCellValue(df.format(item['waktu'] as DateTime)),
        TextCellValue(item['namaBarang'] ?? '-'),
        TextCellValue(item['konveksi'] ?? '-'),
        IntCellValue(item['jumlah'] ?? item['keluar'] ?? item['masuk'] ?? 0),
        TextCellValue(item['satuan'] ?? '-'),
        TextCellValue(item['warna'] ?? '-'),
        TextCellValue(item['ukuran'] ?? '-'),
        TextCellValue(item['user'] ?? '-'),
      ]);
    }

    final fileName =
        'laporan_${DateFormat('ddMMyyyy_HHmmss').format(DateTime.now())}.xlsx';

    final bytes = excel.encode();

    if (bytes == null) {
      throw Exception('Gagal generate Excel');
    }

    // ================= WEB =================
    if (kIsWeb) {
      final blob = html.Blob([bytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);

      html.AnchorElement(href: url)
        ..setAttribute('download', fileName)
        ..click();

      html.Url.revokeObjectUrl(url);

      debugPrint('Excel downloaded (Web): $fileName');
      return;
    }

    // ================= MOBILE / DESKTOP =================
    final dir = await getApplicationDocumentsDirectory();

    final file = File('${dir.path}/$fileName');

    await file.writeAsBytes(bytes, flush: true);

    debugPrint('Excel saved: ${file.path}');
  } catch (e, st) {
    debugPrint('EXPORT EXCEL ERROR: $e');
    debugPrint('$st');
    rethrow;
  }
}

Future<void> exportPenyerahanKonveksiExcel(
  List<Map<String, dynamic>> data,
) async {
  final excel = Excel.createExcel();
  final sheet = excel['Barang Proses'];
  final headers = [
    'Nomor Penyerahan',
    'Nama Konveksi',
    'Jenis Barang',
    'Ukuran',
    'Warna',
    'Jumlah Diserahkan (pcs)',
    'Jumlah Diterima (pcs)',
    'Sisa di Konveksi (pcs)',
    'Status',
    'Tanggal Penyerahan',
  ];
  sheet.appendRow(headers.map(TextCellValue.new).toList());

  for (final item in data) {
    final waktu = item['waktu'];
    sheet.appendRow([
      TextCellValue((item['nomor'] ?? '').toString()),
      TextCellValue((item['konveksi'] ?? '').toString()),
      TextCellValue((item['namaBarang'] ?? '').toString()),
      TextCellValue((item['ukuran'] ?? '').toString()),
      TextCellValue((item['warna'] ?? '').toString()),
      _excelNumber(item['jumlah'] as num),
      _excelNumber(item['jumlahDiterima'] as num),
      _excelNumber(item['sisa'] as num),
      TextCellValue((item['status'] ?? '').toString()),
      TextCellValue(
        waktu is DateTime ? DateFormat('dd-MM-yyyy HH:mm').format(waktu) : '-',
      ),
    ]);
  }

  final bytes = excel.encode();
  if (bytes == null) {
    throw StateError('Gagal membuat data Excel barang proses.');
  }
  final fileName =
      'barang_proses_konveksi_${DateFormat('ddMMyyyy_HHmmss').format(DateTime.now())}.xlsx';

  if (kIsWeb) {
    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', fileName)
      ..click();
    html.Url.revokeObjectUrl(url);
    return;
  }

  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
}

CellValue _excelNumber(num value) =>
    value == value.roundToDouble()
        ? IntCellValue(value.toInt())
        : DoubleCellValue(value.toDouble());
