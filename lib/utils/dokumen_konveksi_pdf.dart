import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

String _tanggalDokumen(DateTime tanggal) =>
    DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(tanggal);

pw.Widget _baris(String label, String nilai) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(width: 125, child: pw.Text(label)),
        pw.Text(': '),
        pw.Expanded(child: pw.Text(nilai.isEmpty ? '-' : nilai)),
      ],
    ),
  );
}

Future<void> cetakSuratJalanKonveksi({
  required String nomor,
  required String konveksi,
  required String namaBarang,
  required int jumlah,
  required String warna,
  required String ukuran,
  required String keterangan,
  required DateTime waktu,
}) async {
  await initializeDateFormatting('id_ID', null);
  final pdf = pw.Document();
  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build:
          (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'SURAT JALAN / BUKTI PENYERAHAN',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Center(child: pw.Text('GUDANG')),
              pw.SizedBox(height: 24),
              _baris('Nomor dokumen', nomor),
              _baris('Tanggal ambil', _tanggalDokumen(waktu)),
              _baris('Nama konveksi', konveksi),
              pw.SizedBox(height: 18),
              pw.Text(
                'RINCIAN BARANG',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 8),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey700),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey300,
                    ),
                    children:
                        [
                              'Nama Barang',
                              'Jumlah (pcs)',
                              'Warna Barang',
                              'Ukuran',
                              'Keterangan',
                            ]
                            .map(
                              (v) => pw.Padding(
                                padding: const pw.EdgeInsets.all(7),
                                child: pw.Text(
                                  v,
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                  pw.TableRow(
                    children:
                        [
                              namaBarang,
                              jumlah.toString(),
                              warna.isEmpty ? 'Diisi saat terima' : warna,
                              ukuran,
                              keterangan.isEmpty ? '-' : keterangan,
                            ]
                            .map(
                              (v) => pw.Padding(
                                padding: const pw.EdgeInsets.all(7),
                                child: pw.Text(
                                  v,
                                  style: const pw.TextStyle(fontSize: 9),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ],
              ),
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Yang menyerahkan'),
                      pw.SizedBox(height: 65),
                      pw.Text('(____________________)'),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Penerima / Konveksi'),
                      pw.SizedBox(height: 65),
                      pw.Text('(____________________)'),
                    ],
                  ),
                ],
              ),
            ],
          ),
    ),
  );
  await Printing.layoutPdf(
    name: 'surat_jalan_$nomor',
    onLayout: (_) async => pdf.save(),
  );
}

Future<void> cetakSuratTerimaKonveksi({
  required String nomor,
  required String konveksi,
  required String namaBarang,
  required int jumlahDiserahkan,
  required int jumlahDiterima,
  required String warna,
  required String ukuran,
  required String keterangan,
  required DateTime waktu,
}) async {
  await initializeDateFormatting('id_ID', null);
  final pdf = pw.Document();
  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build:
          (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'SURAT TANDA TERIMA BARANG',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Center(child: pw.Text('HASIL KONVEKSI')),
              pw.SizedBox(height: 24),
              _baris('Nomor dokumen', nomor),
              _baris('Tanggal diterima', _tanggalDokumen(waktu)),
              _baris('Nama konveksi', konveksi),
              pw.SizedBox(height: 18),
              pw.Text(
                'RINCIAN BARANG',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 8),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey700),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey300,
                    ),
                    children:
                        [
                              'Nama Barang',
                              'Diserahkan (pcs)',
                              'Diterima (pcs)',
                              'Warna Barang',
                              'Ukuran',
                            ]
                            .map(
                              (v) => pw.Padding(
                                padding: const pw.EdgeInsets.all(7),
                                child: pw.Text(
                                  v,
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                  pw.TableRow(
                    children:
                        [
                              namaBarang,
                              jumlahDiserahkan.toString(),
                              jumlahDiterima.toString(),
                              warna,
                              ukuran,
                            ]
                            .map(
                              (v) => pw.Padding(
                                padding: const pw.EdgeInsets.all(7),
                                child: pw.Text(
                                  v,
                                  style: const pw.TextStyle(fontSize: 9),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              _baris(
                'Total jumlah barang diserahkan',
                jumlahDiserahkan.toString(),
              ),
              _baris('Total jumlah barang diterima', jumlahDiterima.toString()),
              pw.SizedBox(height: 12),
              _baris('Keterangan', keterangan),
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Yang menyerahkan'),
                      pw.SizedBox(height: 65),
                      pw.Text('(____________________)'),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Yang menerima'),
                      pw.SizedBox(height: 65),
                      pw.Text('(____________________)'),
                    ],
                  ),
                ],
              ),
            ],
          ),
    ),
  );
  await Printing.layoutPdf(
    name: 'surat_terima_$nomor',
    onLayout: (_) async => pdf.save(),
  );
}

Future<void> cetakKuitansiRevisiKonveksi({
  required String nomor,
  required String konveksiLama,
  required String namaBarangLama,
  required int jumlahLama,
  required String warnaLama,
  required String ukuranLama,
  required String keteranganLama,
  required DateTime waktuLama,
  required String konveksiBaru,
  required String namaBarangBaru,
  required int jumlahBaru,
  required String warnaBaru,
  required String ukuranBaru,
  required String keteranganBaru,
  required DateTime waktuRevisi,
}) async {
  await initializeDateFormatting('id_ID', null);
  final pdf = pw.Document();

  pw.Widget bagian({
    required String judul,
    required String status,
    required PdfColor warnaStatus,
    required String konveksi,
    required String namaBarang,
    required int jumlah,
    required String warnaBarang,
    required String ukuran,
    required String keterangan,
    required DateTime waktu,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(18),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: warnaStatus, width: 2),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                judul,
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                color: warnaStatus,
                child: pw.Text(
                  status,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          _baris('Nomor kuitansi', nomor),
          _baris('Tanggal', _tanggalDokumen(waktu)),
          _baris('Nama konveksi', konveksi),
          pw.Divider(),
          _baris('Nama barang', namaBarang),
          _baris('Jumlah', '$jumlah pcs'),
          _baris(
            'Warna barang',
            warnaBarang.isEmpty ? 'Diisi saat terima' : warnaBarang,
          ),
          _baris('Ukuran', ukuran),
          _baris('Keterangan', keterangan),
        ],
      ),
    );
  }

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build:
          (context) => [
            pw.Center(
              child: pw.Text(
                'KUITANSI PENYERAHAN - DOKUMEN REVISI',
                style: pw.TextStyle(
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Center(child: pw.Text('Nomor dokumen: $nomor')),
            pw.SizedBox(height: 18),
            bagian(
              judul: 'DATA KUITANSI SEBELUM REVISI',
              status: 'DIBATALKAN',
              warnaStatus: PdfColors.red700,
              konveksi: konveksiLama,
              namaBarang: namaBarangLama,
              jumlah: jumlahLama,
              warnaBarang: warnaLama,
              ukuran: ukuranLama,
              keterangan: keteranganLama,
              waktu: waktuLama,
            ),
            pw.SizedBox(height: 18),
            pw.Center(
              child: pw.Text(
                '↓ DATA YANG DIPERBARUI ↓',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
            pw.SizedBox(height: 12),
            bagian(
              judul: 'KUITANSI REVISI / DATA TERBARU',
              status: 'BERLAKU',
              warnaStatus: PdfColors.green700,
              konveksi: konveksiBaru,
              namaBarang: namaBarangBaru,
              jumlah: jumlahBaru,
              warnaBarang: warnaBaru,
              ukuran: ukuranBaru,
              keterangan: keteranganBaru,
              waktu: waktuRevisi,
            ),
            pw.SizedBox(height: 22),
            pw.Text(
              'Catatan: Bagian data lama hanya sebagai pembanding dan tidak berlaku. Gunakan data revisi sebagai acuan penyerahan.',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 18),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(
                  children: [
                    pw.Text('Yang menyerahkan'),
                    pw.SizedBox(height: 45),
                    pw.Text('(____________________)'),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Penerima / Konveksi'),
                    pw.SizedBox(height: 45),
                    pw.Text('(____________________)'),
                  ],
                ),
              ],
            ),
          ],
    ),
  );
  await Printing.layoutPdf(
    name: 'kuitansi_revisi_$nomor',
    onLayout: (_) async => pdf.save(),
  );
}

/// Surat jalan untuk satu penyerahan dengan banyak jenis/item barang.
Future<void> cetakSuratJalanKonveksiBanyak({
  required String nomor,
  required String konveksi,
  required List<Map<String, dynamic>> items,
  required DateTime waktu,
}) async {
  await initializeDateFormatting('id_ID', null);
  final pdf = pw.Document();
  final totalJumlahBarang = items.fold<int>(0, (total, item) {
    final nilai = item['jumlah'];
    final jumlah = nilai is num ? nilai.toInt() : int.tryParse('$nilai') ?? 0;
    return total + jumlah;
  });
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build:
          (context) => [
            pw.Center(
              child: pw.Text(
                'SURAT JALAN / BUKTI PENYERAHAN',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Center(child: pw.Text('GUDANG')),
            pw.SizedBox(height: 24),
            _baris('Nomor dokumen', nomor),
            _baris('Tanggal ambil', _tanggalDokumen(waktu)),
            _baris('Nama konveksi', konveksi),
            pw.SizedBox(height: 18),
            pw.Text(
              'RINCIAN BARANG',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey700),
              columnWidths: {
                0: const pw.FlexColumnWidth(0.6),
                1: const pw.FlexColumnWidth(2.2),
                2: const pw.FlexColumnWidth(0.9),
                3: const pw.FlexColumnWidth(0.8),
                4: const pw.FlexColumnWidth(1),
                5: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children:
                      [
                            'No',
                            'Nama Barang',
                            'Jumlah (pcs)',
                            'Warna Barang',
                            'Ukuran',
                            'Keterangan',
                          ]
                          .map(
                            (v) => pw.Padding(
                              padding: const pw.EdgeInsets.all(6),
                              child: pw.Text(
                                v,
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
                ...items.asMap().entries.map((entry) {
                  final item = entry.value;
                  final values = [
                    '${entry.key + 1}',
                    (item['namaBarang'] ?? '').toString(),
                    (item['jumlah'] ?? 0).toString(),
                    (item['warna'] ?? '').toString().isEmpty
                        ? 'Diisi saat terima'
                        : (item['warna'] ?? '').toString(),
                    (item['ukuran'] ?? '').toString(),
                    (item['keterangan'] ?? '').toString().isEmpty
                        ? '-'
                        : (item['keterangan'] ?? '').toString(),
                  ];
                  return pw.TableRow(
                    children:
                        values
                            .map(
                              (v) => pw.Padding(
                                padding: const pw.EdgeInsets.all(6),
                                child: pw.Text(
                                  v,
                                  style: const pw.TextStyle(fontSize: 8),
                                ),
                              ),
                            )
                            .toList(),
                  );
                }),
              ],
            ),
            pw.SizedBox(height: 10),
            _baris('Total jumlah barang', totalJumlahBarang.toString()),
            pw.SizedBox(height: 45),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  children: [
                    pw.Text('Yang menyerahkan'),
                    pw.SizedBox(height: 65),
                    pw.Text('(____________________)'),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Penerima / Konveksi'),
                    pw.SizedBox(height: 65),
                    pw.Text('(____________________)'),
                  ],
                ),
              ],
            ),
          ],
    ),
  );
  await Printing.layoutPdf(
    name: 'surat_jalan_$nomor',
    onLayout: (_) async => pdf.save(),
  );
}
