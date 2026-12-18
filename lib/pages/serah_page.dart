import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/firestore_service.dart';
import '../utils/dokumen_konveksi_pdf.dart';

class BarangKeluarPage extends StatefulWidget {
  const BarangKeluarPage({super.key, required bool embedded});

  @override
  State<BarangKeluarPage> createState() => _BarangKeluarPageState();
}

class _BarangKeluarPageState extends State<BarangKeluarPage> {
  final TextEditingController konveksiCtrl = TextEditingController();
  final List<String> daftarSatuan = ['pcs', 'kodi'];

  @override
  void dispose() {
    konveksiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Penyerahan ke Konveksi')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirestoreService.getPenyerahanKonveksi(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Gagal memuat data penyerahan:\n${snapshot.error}'),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('Belum ada data penyerahan ke konveksi.'),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 1250,
                child: Table(
                  border: TableBorder.all(color: Colors.grey.shade300),
                  columnWidths: const {
                    0: FlexColumnWidth(0.7),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(1.6),
                    3: FlexColumnWidth(2),
                    4: FlexColumnWidth(0.9),
                    5: FlexColumnWidth(0.8),
                    6: FlexColumnWidth(1),
                    7: FlexColumnWidth(1.7),
                    8: FlexColumnWidth(0.8),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(color: Colors.blue.shade700),
                      children: [
                        _header('No'),
                        _header('Nomor Penyerahan'),
                        _header('Tanggal Ambil'),
                        _header('Nama Konveksi'),
                        _header('Nama Barang'),
                        _header('Jumlah'),
                        _header('Ukuran'),
                        _header('Keterangan'),
                        _header('Aksi'),
                      ],
                    ),
                    ...docs.asMap().entries.map((entry) {
                      final index = entry.key;
                      final doc = entry.value;
                      final data = doc.data();
                      final tanggal = _formatTanggal(data['waktu']);
                      final nomor =
                          (data['nomorPenyerahan'] ?? 'SJ-${doc.id}')
                              .toString();
                      final konveksi = (data['konveksi'] ?? '-').toString();
                      final nama =
                          (data['nama_barang'] ?? data['namaBarang'] ?? '-')
                              .toString();
                      final jumlah = (data['jumlah'] ?? 0).toString();
                      final satuan = (data['satuan'] ?? 'pcs').toString();
                      final ukuran = (data['ukuran'] ?? '-').toString();
                      final keterangan = (data['keterangan'] ?? '-').toString();

                      return TableRow(
                        decoration: BoxDecoration(
                          color:
                              index.isEven ? Colors.grey.shade50 : Colors.white,
                        ),
                        children: [
                          _cell('${index + 1}', center: true),
                          _cell(nomor),
                          _cell(tanggal, center: true),
                          _cell(konveksi),
                          _cell(nama),
                          _cell('$jumlah $satuan', center: true),
                          _cell(ukuran, center: true),
                          _cell(keterangan),
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: IconButton(
                              tooltip: 'Edit item penyerahan',
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed:
                                  () => _dialogPenyerahan(
                                    penyerahanId: doc.id,
                                    nomor: nomor,
                                    konveksi: konveksi,
                                    namaBarang: nama,
                                    jumlah: jumlah,
                                    satuan: satuan,
                                    ukuran: ukuran,
                                    keterangan: keterangan,
                                    waktuLama:
                                        data['waktu'] is Timestamp
                                            ? (data['waktu'] as Timestamp)
                                                .toDate()
                                            : DateTime.now(),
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
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Buat penyerahan dengan banyak barang',
        onPressed: () => _dialogPenyerahan(),
        child: const Icon(Icons.add, color: Colors.green),
      ),
    );
  }

  String _formatTanggal(dynamic value) {
    DateTime? tanggal;
    if (value is Timestamp) tanggal = value.toDate().toLocal();
    if (value is DateTime) tanggal = value.toLocal();
    if (tanggal == null) return '-';
    String p(int v) => v.toString().padLeft(2, '0');
    return '${p(tanggal.day)}/${p(tanggal.month)}/${tanggal.year} ${p(tanggal.hour)}:${p(tanggal.minute)}';
  }

  Widget _header(String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
    child: Text(
      value,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      textAlign: TextAlign.center,
    ),
  );

  Widget _cell(String value, {bool center = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
    child: Text(
      value,
      style: const TextStyle(fontSize: 12),
      textAlign: center ? TextAlign.center : TextAlign.left,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
  );

  Future<void> _dialogPenyerahan({
    String? penyerahanId,
    String nomor = '',
    String konveksi = '',
    String namaBarang = '',
    String jumlah = '',
    String satuan = 'pcs',
    String ukuran = '',
    String keterangan = '',
    DateTime? waktuLama,
  }) async {
    final sedangEdit = penyerahanId != null;
    var opsiNamaBarang = <String>[];
    var opsiUkuran = <String>[];
    try {
      opsiNamaBarang = await FirestoreService.getOpsiPenyerahan('nama_barang');
      opsiUkuran = await FirestoreService.getOpsiPenyerahan('ukuran');
    } catch (_) {
      // Input manual tetap dapat digunakan jika daftar pilihan belum tersedia.
    }
    if (!mounted) return;
    konveksiCtrl.text = konveksi == '-' ? '' : konveksi;
    final items = <_ItemPenyerahanForm>[
      _ItemPenyerahanForm(
        nama: namaBarang == '-' ? '' : namaBarang,
        jumlah: jumlah,
        satuan: daftarSatuan.contains(satuan) ? satuan : 'pcs',
        ukuran: ukuran == '-' ? '' : ukuran,
        keterangan: keterangan == '-' ? '' : keterangan,
      ),
    ];

    void disposeItems() {
      for (final item in items) {
        item.dispose();
      }
    }

    var pilihanGagalDisimpan = false;
    Future<void> simpanPilihanBaru() async {
      for (final item in items) {
        for (final entry in [
          ('nama_barang', item.namaCtrl.text.trim()),
          ('ukuran', item.ukuranCtrl.text.trim()),
        ]) {
          try {
            await FirestoreService.simpanOpsiPenyerahan(
              jenis: entry.$1,
              nilai: entry.$2,
            );
          } catch (_) {
            pilihanGagalDisimpan = true;
          }
        }
      }
    }

    await showDialog<void>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (dialogContext, setDialogState) => AlertDialog(
                  scrollable: true,
                  title: Text(
                    sedangEdit
                        ? 'Edit Item Penyerahan'
                        : 'Penyerahan Banyak Barang',
                  ),
                  content: SizedBox(
                    width: 620,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Satu nomor penyerahan dapat memuat beberapa jenis barang. Penyerahan ini tidak mengurangi stok gudang.',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: konveksiCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Nama konveksi',
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...items.asMap().entries.map((entry) {
                          final index = entry.key;
                          final item = entry.value;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Barang ${index + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (!sedangEdit && items.length > 1)
                                        IconButton(
                                          tooltip: 'Hapus item',
                                          onPressed: () {
                                            setDialogState(() {
                                              items.removeAt(index).dispose();
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.red,
                                          ),
                                        ),
                                    ],
                                  ),
                                  DropdownMenu<String>(
                                    controller: item.namaCtrl,
                                    enableFilter: true,
                                    enableSearch: true,
                                    requestFocusOnTap: true,
                                    expandedInsets: EdgeInsets.zero,
                                    label: const Text('Nama barang'),
                                    dropdownMenuEntries:
                                        opsiNamaBarang
                                            .map(
                                              (value) => DropdownMenuEntry(
                                                value: value,
                                                label: value,
                                              ),
                                            )
                                            .toList(),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: TextField(
                                          controller: item.jumlahCtrl,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Jumlah',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: item.satuan,
                                          items:
                                              daftarSatuan
                                                  .map(
                                                    (v) => DropdownMenuItem(
                                                      value: v,
                                                      child: Text(v),
                                                    ),
                                                  )
                                                  .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setDialogState(
                                                () => item.satuan = v,
                                              );
                                            }
                                          },
                                          decoration: const InputDecoration(
                                            labelText: 'Satuan',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  DropdownMenu<String>(
                                    controller: item.ukuranCtrl,
                                    enableFilter: true,
                                    enableSearch: true,
                                    requestFocusOnTap: true,
                                    expandedInsets: EdgeInsets.zero,
                                    label: const Text('Ukuran'),
                                    hintText: 'Contoh: S, M, L, XL',
                                    dropdownMenuEntries:
                                        opsiUkuran
                                            .map(
                                              (value) => DropdownMenuEntry(
                                                value: value,
                                                label: value,
                                              ),
                                            )
                                            .toList(),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: item.keteranganCtrl,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Keterangan / warna (opsional)',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (!sedangEdit)
                          OutlinedButton.icon(
                            onPressed:
                                () => setDialogState(
                                  () => items.add(_ItemPenyerahanForm()),
                                ),
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah Barang'),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        final namaKonveksi = konveksiCtrl.text.trim();
                        if (namaKonveksi.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Nama konveksi wajib diisi.'),
                            ),
                          );
                          return;
                        }
                        final dataItems = <Map<String, dynamic>>[];
                        for (var i = 0; i < items.length; i++) {
                          final item = items[i];
                          final nama = item.namaCtrl.text.trim();
                          final qty = int.tryParse(item.jumlahCtrl.text.trim());
                          final size = item.ukuranCtrl.text.trim();
                          if (nama.isEmpty ||
                              qty == null ||
                              qty <= 0 ||
                              size.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Lengkapi nama, jumlah (> 0), dan ukuran pada Barang ${i + 1}.',
                                ),
                              ),
                            );
                            return;
                          }
                          dataItems.add({
                            'namaBarang': nama,
                            'jumlah': qty,
                            'satuan': item.satuan,
                            'ukuran': size,
                            'keterangan': item.keteranganCtrl.text.trim(),
                          });
                        }

                        try {
                          if (sedangEdit) {
                            final waktuRevisi = DateTime.now();
                            final item = dataItems.single;
                            await FirestoreService.updatePenyerahanKonveksi(
                              penyerahanId: penyerahanId,
                              namaBarang: item['namaBarang'] as String,
                              jumlah: item['jumlah'] as int,
                              satuan: item['satuan'] as String,
                              konveksi: namaKonveksi,
                              ukuran: item['ukuran'] as String,
                              keterangan: item['keterangan'] as String,
                            );
                            await simpanPilihanBaru();
                            try {
                              await cetakKuitansiRevisiKonveksi(
                                nomor: nomor,
                                konveksiLama: konveksi,
                                namaBarangLama: namaBarang,
                                jumlahLama: int.tryParse(jumlah) ?? 0,
                                satuanLama: satuan,
                                ukuranLama: ukuran,
                                keteranganLama: keterangan,
                                waktuLama: waktuLama ?? waktuRevisi,
                                konveksiBaru: namaKonveksi,
                                namaBarangBaru: item['namaBarang'] as String,
                                jumlahBaru: item['jumlah'] as int,
                                satuanBaru: item['satuan'] as String,
                                ukuranBaru: item['ukuran'] as String,
                                keteranganBaru: item['keterangan'] as String,
                                waktuRevisi: waktuRevisi,
                              );
                            } catch (printError) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Data direvisi, tetapi PDF revisi gagal dibuka: $printError',
                                    ),
                                  ),
                                );
                              }
                            }
                          } else {
                            final waktu = DateTime.now();
                            final nomorBaru =
                                'SJ-${DateFormat('yyyyMMdd-HHmmss-SSS').format(waktu)}';
                            await FirestoreService.barangKeluarBanyak(
                              nomorPenyerahan: nomorBaru,
                              konveksi: namaKonveksi,
                              items: dataItems,
                              waktu: Timestamp.fromDate(waktu),
                            );
                            await simpanPilihanBaru();
                            try {
                              await cetakSuratJalanKonveksiBanyak(
                                nomor: nomorBaru,
                                konveksi: namaKonveksi,
                                items: dataItems,
                                waktu: waktu,
                              );
                            } catch (printError) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Data tersimpan, tetapi PDF surat jalan gagal dibuka: $printError',
                                    ),
                                  ),
                                );
                              }
                            }
                          }

                          if (!mounted || !dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                sedangEdit
                                    ? (pilihanGagalDisimpan
                                        ? 'Penyerahan diperbarui, tetapi sebagian pilihan belum tersimpan.'
                                        : 'Item penyerahan berhasil diperbarui.')
                                    : (pilihanGagalDisimpan
                                        ? 'Penyerahan tersimpan, tetapi sebagian pilihan belum tersimpan.'
                                        : 'Penyerahan berhasil disimpan.'),
                              ),
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal menyimpan penyerahan: $e'),
                            ),
                          );
                        }
                      },
                      child: Text(
                        sedangEdit ? 'Simpan Perubahan' : 'Simpan Penyerahan',
                      ),
                    ),
                  ],
                ),
          ),
    );
    disposeItems();
  }
}

class _ItemPenyerahanForm {
  _ItemPenyerahanForm({
    String nama = '',
    String jumlah = '',
    this.satuan = 'pcs',
    String ukuran = '',
    String keterangan = '',
  }) {
    namaCtrl.text = nama;
    jumlahCtrl.text = jumlah;
    ukuranCtrl.text = ukuran;
    keteranganCtrl.text = keterangan;
  }

  final namaCtrl = TextEditingController();
  final jumlahCtrl = TextEditingController();
  final ukuranCtrl = TextEditingController();
  final keteranganCtrl = TextEditingController();
  String satuan;

  void dispose() {
    namaCtrl.dispose();
    jumlahCtrl.dispose();
    ukuranCtrl.dispose();
    keteranganCtrl.dispose();
  }
}
