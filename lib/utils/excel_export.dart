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
      TextCellValue('Warna'),
      TextCellValue('Ukuran'),
      TextCellValue('User'),
    ]);
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('FF4B5563'),
    );
    final zebraStyle = CellStyle(
      backgroundColorHex: ExcelColor.fromHexString('FFF3F4F6'),
    );
    for (var column = 0; column < 7; column++) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0))
          .cellStyle = headerStyle;
    }

    final df = DateFormat('dd-MM-yyyy HH:mm');

    // Data
    for (var dataIndex = 0; dataIndex < data.length; dataIndex++) {
      final item = data[dataIndex];
      sheet.appendRow([
        TextCellValue(df.format(item['waktu'] as DateTime)),
        TextCellValue(item['namaBarang'] ?? '-'),
        TextCellValue(item['konveksi'] ?? '-'),
        IntCellValue(item['jumlah'] ?? item['keluar'] ?? item['masuk'] ?? 0),
        TextCellValue(item['warna'] ?? '-'),
        TextCellValue(item['ukuran'] ?? '-'),
        TextCellValue(item['user'] ?? '-'),
      ]);
      if (dataIndex.isEven) {
        for (var column = 0; column < 7; column++) {
          sheet
              .cell(
                CellIndex.indexByColumnRow(
                  columnIndex: column,
                  rowIndex: dataIndex + 1,
                ),
              )
              .cellStyle = zebraStyle;
        }
      }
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
