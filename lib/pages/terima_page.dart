import 'dart:ui' show PointerDeviceKind;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../utils/dokumen_konveksi_pdf.dart';

class BarangMasukPage extends StatefulWidget {
  const BarangMasukPage({super.key});

  @override
  State<BarangMasukPage> createState() => _BarangMasukPageState();
}

class _BarangMasukPageState extends State<BarangMasukPage> {
  final _hasilKonveksiScrollController = ScrollController();
  final _barangDiterimaScrollController = ScrollController();

  @override
  void dispose() {
    _hasilKonveksiScrollController.dispose();
    _barangDiterimaScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Terima Barang Dari Konveksi'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Masih di Konveksi'),
              Tab(text: 'Barang Diterima'),
            ],
          ),
        ),
        body: TabBarView(
          children: [_buildPenyerahanTab(), _buildBarangDiterimaTab()],
        ),
      ),
    );
  }

  Widget _buildPenyerahanTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.getPenyerahanKonveksi(
        ownOnly: AuthService.isKonveksi(),
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Gagal memuat penyerahan:\n${snapshot.error}'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs =
            (snapshot.data?.docs ?? []).where((doc) {
              final data = doc.data();
              return data['status'] != 'selesai' &&
                  data['status'] != 'diterima' &&
                  data['diterimaAt'] is! Timestamp;
            }).toList();
        docs.sort((a, b) {
          final waktuA = a.data()['waktu'];
          final waktuB = b.data()['waktu'];
          final dateA = waktuA is Timestamp ? waktuA.toDate() : DateTime(0);
          final dateB = waktuB is Timestamp ? waktuB.toDate() : DateTime(0);
          return dateB.compareTo(dateA);
        });
        if (docs.isEmpty) {
          return const Center(
            child: Text(
              'Belum ada data penyerahan dari halaman Barang Keluar.',
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Scrollbar(
            controller: _hasilKonveksiScrollController,
            thumbVisibility: true,
            interactive: true,
            scrollbarOrientation: ScrollbarOrientation.bottom,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.invertedStylus,
                },
              ),
              child: SingleChildScrollView(
                controller: _hasilKonveksiScrollController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 1500,
                  child: Table(
                    border: TableBorder.all(color: Colors.grey.shade300),
                    columnWidths: const {
                      0: FlexColumnWidth(0.5),
                      1: FlexColumnWidth(1.1),
                      2: FlexColumnWidth(1.1),
                      3: FlexColumnWidth(1.5),
                      4: FlexColumnWidth(1),
                      5: FlexColumnWidth(1),
                      6: FlexColumnWidth(1),
                      7: FlexColumnWidth(1.2),
                      8: FlexColumnWidth(2.5),
                      9: FlexColumnWidth(1),
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: Colors.blue.shade700),
                        children:
                            [
                              'No',
                              'Nomor Penyerahan',
                              'Nama Konveksi',
                              'Nama Barang',
                              'Jumlah',
                              'Sisa',
                              'Warna Barang',
                              'Tanggal Ambil',
                              'Keterangan',
                              'Aksi',
                            ].map(_buildHeaderCell).toList(),
                      ),
                      ...docs.asMap().entries.map((entry) {
                        final index = entry.key;
                        final doc = entry.value;
                        final data = doc.data();
                        final namaBarang =
                            (data['nama_barang'] ?? data['namaBarang'] ?? '-')
                                .toString();
                        final konveksi = (data['konveksi'] ?? '-').toString();
                        final nomorPenyerahan =
                            (data['nomorPenyerahan'] ?? 'SJ-${doc.id}')
                                .toString();
                        final jumlah = (data['jumlah'] ?? 0).toString();
                        final totalDiserahkan =
                            data['jumlah'] is num ? (data['jumlah'] as num) : 0;
                        final totalDiterima =
                            data['jumlahDiterima'] is num
                                ? (data['jumlahDiterima'] as num)
                                : 0;
                        final sisa =
                            (totalDiserahkan - totalDiterima)
                                .clamp(0, totalDiserahkan)
                                .toString();
                        final warnaBarang = (data['warna'] ?? '').toString();
                        final ukuran = (data['ukuran'] ?? '-').toString();
                        final sudahDiterima =
                            data['status'] == 'selesai' ||
                            data['status'] == 'diterima' ||
                            data['diterimaAt'] is Timestamp;
                        final jumlahDiterima =
                            (data['jumlahDiterima'] ?? 0).toString();
                        final waktuAmbil =
                            data['lastDiterimaAt'] ?? data['diterimaAt'];
                        final tanggalAmbil =
                            waktuAmbil is Timestamp
                                ? DateFormat(
                                  'dd-MM-yyyy',
                                ).format(waktuAmbil.toDate())
                                : '-';
                        final keterangan =
                            (data['keterangan'] ?? '').toString();

                        return TableRow(
                          decoration: BoxDecoration(
                            color:
                                index.isEven
                                    ? Colors.grey.shade50
                                    : Colors.white,
                          ),
                          children: [
                            _buildDataCell(
                              '${index + 1}',
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(nomorPenyerahan),
                            _buildDataCell(konveksi),
                            _buildDataCell(namaBarang),
                            _buildDataCell(jumlah, textAlign: TextAlign.center),
                            _buildDataCell(sisa, textAlign: TextAlign.center),
                            _buildDataCell(
                              warnaBarang.isEmpty
                                  ? 'Diisi saat terima'
                                  : warnaBarang,
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(
                              tanggalAmbil,
                              textAlign: TextAlign.center,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      keterangan.isEmpty ? '-' : keterangan,
                                      style: const TextStyle(fontSize: 12),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(4),
                              child: FilledButton.icon(
                                onPressed:
                                    sudahDiterima
                                        ? null
                                        : () => _konfirmasiPenerimaan(
                                          penyerahanId: doc.id,
                                          namaBarang: namaBarang,
                                          ukuran: ukuran,
                                          konveksi: konveksi,
                                          jumlah: jumlah,
                                          warnaBarang: warnaBarang,
                                          jumlahDiterima: jumlahDiterima,
                                        ),
                                icon: Icon(
                                  sudahDiterima
                                      ? Icons.check_circle
                                      : Icons.move_to_inbox_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  sudahDiterima ? 'Selesai' : 'Terima',
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBarangDiterimaTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.getPenyerahanKonveksi(
        ownOnly: AuthService.isKonveksi(),
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Gagal memuat barang diterima:\n${snapshot.error}'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs =
            (snapshot.data?.docs ?? []).where((doc) {
              final data = doc.data();
              return data['status'] == 'selesai' ||
                  data['status'] == 'diterima' ||
                  data['diterimaAt'] is Timestamp;
            }).toList();
        docs.sort((a, b) {
          final waktuA = a.data()['lastDiterimaAt'] ?? a.data()['waktu'];
          final waktuB = b.data()['lastDiterimaAt'] ?? b.data()['waktu'];
          final dateA = waktuA is Timestamp ? waktuA.toDate() : DateTime(0);
          final dateB = waktuB is Timestamp ? waktuB.toDate() : DateTime(0);
          return dateB.compareTo(dateA);
        });

        if (docs.isEmpty) {
          return const Center(
            child: Text('Belum ada penyerahan yang ditandai selesai.'),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Scrollbar(
            controller: _barangDiterimaScrollController,
            thumbVisibility: true,
            interactive: true,
            scrollbarOrientation: ScrollbarOrientation.bottom,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.invertedStylus,
                },
              ),
              child: SingleChildScrollView(
                controller: _barangDiterimaScrollController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 1550,
                  child: Table(
                    border: TableBorder.all(color: Colors.grey.shade300),
                    columnWidths: const {
                      0: FlexColumnWidth(0.6),
                      1: FlexColumnWidth(1.6),
                      2: FlexColumnWidth(1.5),
                      3: FlexColumnWidth(1.5),
                      4: FlexColumnWidth(1.5),
                      5: FlexColumnWidth(1),
                      6: FlexColumnWidth(1),
                      7: FlexColumnWidth(1),
                      8: FlexColumnWidth(2),
                      9: FlexColumnWidth(2),
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: Colors.green.shade700),
                        children:
                            [
                              'No',
                              'Nomor Penyerahan',
                              'Nama Konveksi',
                              'Nama Barang',
                              'Tanggal Ambil / Terima',
                              'Diserahkan',
                              'Diterima',
                              'Warna Barang',
                              'Keterangan Penyerahan',
                              'Keterangan Penerimaan',
                            ].map(_buildHeaderCell).toList(),
                      ),
                      ...docs.asMap().entries.map((entry) {
                        final index = entry.key;
                        final doc = entry.value;
                        final data = doc.data();
                        final namaBarang =
                            (data['nama_barang'] ?? data['namaBarang'] ?? '-')
                                .toString();
                        final konveksi = (data['konveksi'] ?? '-').toString();
                        final nomor =
                            (data['nomorPenyerahan'] ?? 'SJ-${doc.id}')
                                .toString();
                        final jumlah = (data['jumlah'] ?? 0).toString();
                        final jumlahDiterima =
                            (data['jumlahDiterima'] ?? 0).toString();
                        final warna = (data['warna'] ?? '').toString();
                        final waktu =
                            data['lastDiterimaAt'] ??
                            data['diterimaAt'] ??
                            data['waktu'];
                        final tanggal =
                            waktu is Timestamp
                                ? DateFormat(
                                  'dd-MM-yyyy HH:mm',
                                ).format(waktu.toDate())
                                : '-';
                        final keteranganPenyerahan =
                            (data['keterangan'] ?? '').toString();
                        final keteranganPenerimaan =
                            (data['keteranganPenerimaan'] ?? '').toString();

                        return TableRow(
                          decoration: BoxDecoration(
                            color:
                                index.isEven
                                    ? Colors.grey.shade50
                                    : Colors.white,
                          ),
                          children: [
                            _buildDataCell(
                              '${index + 1}',
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(nomor),
                            _buildDataCell(konveksi),
                            _buildDataCell(namaBarang),
                            _buildDataCell(
                              tanggal,
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(jumlah, textAlign: TextAlign.center),
                            _buildDataCell(
                              jumlahDiterima,
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(
                              warna.isEmpty ? 'Belum diisi' : warna,
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(
                              keteranganPenyerahan.isEmpty
                                  ? '-'
                                  : keteranganPenyerahan,
                            ),
                            _buildDataCell(
                              keteranganPenerimaan.isEmpty
                                  ? '-'
                                  : keteranganPenerimaan,
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildDataCell(String text, {TextAlign textAlign = TextAlign.left}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12),
        textAlign: textAlign,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Future<void> _konfirmasiPenerimaan({
    required String penyerahanId,
    required String namaBarang,
    required String ukuran,
    required String konveksi,
    required String jumlah,
    required String warnaBarang,
    required String jumlahDiterima,
  }) async {
    final totalDiserahkan = int.tryParse(jumlah) ?? 0;
    final totalDiterima = int.tryParse(jumlahDiterima) ?? 0;
    final sisaBelumDiterima = (totalDiserahkan - totalDiterima).clamp(
      0,
      totalDiserahkan,
    );
    final jumlahController = TextEditingController(
      text: sisaBelumDiterima.toString(),
    );
    final warnaController = TextEditingController(text: warnaBarang);
    final keteranganController = TextEditingController();
    var tandaiSelesai = false;

    try {
      final penerimaan = await showDialog<
        ({int jumlah, bool selesai, String warna, String keterangan})
      >(
        context: context,
        builder:
            (dialogContext) => StatefulBuilder(
              builder:
                  (dialogContext, setDialogState) => AlertDialog(
                    scrollable: true,
                    title: const Text('Terima barang dari konveksi'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Konveksi: $konveksi\n'
                          'Nama barang: $namaBarang\n'
                          'Ukuran: $ukuran\n'
                          'Jumlah diserahkan: $jumlah pcs\n'
                          'Sudah diterima: $jumlahDiterima pcs',
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: jumlahController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Jumlah yang diterima (pcs)',
                            helperText:
                                'Boleh berbeda dari jumlah yang diserahkan.',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: warnaController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Warna',
                            hintText: 'Masukkan warna barang',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: keteranganController,
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Keterangan',
                            hintText: 'Catatan penerimaan (opsional)',
                          ),
                        ),
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: tandaiSelesai,
                          title: const Text('Tandai penyerahan selesai'),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (value) {
                            setDialogState(() {
                              tandaiSelesai = value ?? false;
                            });
                          },
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        onPressed: () {
                          final jumlahDiterimaSekarang = int.tryParse(
                            jumlahController.text.trim(),
                          );
                          if (jumlahDiterimaSekarang == null ||
                              jumlahDiterimaSekarang <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Jumlah diterima harus lebih dari 0.',
                                ),
                              ),
                            );
                            return;
                          }
                          final warna = warnaController.text.trim();
                          if (warna.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Warna barang wajib diisi.'),
                              ),
                            );
                            return;
                          }
                          Navigator.pop(dialogContext, (
                            jumlah: jumlahDiterimaSekarang,
                            selesai: tandaiSelesai,
                            warna: warna,
                            keterangan: keteranganController.text.trim(),
                          ));
                        },
                        child: const Text('Terima'),
                      ),
                    ],
                  ),
            ),
      );
      if (penerimaan == null) return;

      final waktuPenerimaan = DateTime.now();
      await FirestoreService.terimaHasilKonveksi(
        penyerahanId: penyerahanId,
        jumlahDiterima: penerimaan.jumlah,
        selesai: penerimaan.selesai,
        warna: penerimaan.warna,
        keterangan: penerimaan.keterangan,
        waktu: waktuPenerimaan,
      );
      try {
        await cetakSuratTerimaKonveksi(
          nomor:
              'ST-${DateFormat('yyyyMMdd-HHmmss-SSS').format(waktuPenerimaan)}',
          konveksi: konveksi,
          namaBarang: namaBarang,
          jumlahDiserahkan: int.tryParse(jumlah) ?? 0,
          jumlahDiterima: penerimaan.jumlah,
          warna: penerimaan.warna,
          ukuran: ukuran,
          keterangan: penerimaan.keterangan,
          waktu: waktuPenerimaan,
        );
      } catch (printError) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Penerimaan tersimpan, tetapi PDF surat terima gagal dibuka: $printError',
              ),
            ),
          );
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            penerimaan.selesai
                ? 'Barang diterima dan penyerahan selesai.'
                : 'Penerimaan parsial dicatat; penyerahan masih menunggu.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menerima barang: $error')));
    } finally {
      jumlahController.dispose();
      warnaController.dispose();
      keteranganController.dispose();
    }
  }
}
