import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';
import '../services/export_service.dart';
import '../auth/login_page.dart';
import '../utils/barang_dialog_helper.dart';

class BarangPage extends StatefulWidget {
  const BarangPage({super.key});
  @override
  State<BarangPage> createState() => _BarangPageState();
}

class _BarangPageState extends State<BarangPage> {
  bool get _canManageStock =>
      AuthService.role == 'owner' ||
      AuthService.role == 'admin' ||
      AuthService.role == 'staff';

  Future<void> _editBarang({
    required String barangId,
    required String nama,
    required String namaBarang,
    required int stok,
    required String satuan,
    required String kategoriAwal,
    required String warna,
    required String ukuran,
    required String keterangan,
  }) async {
    final namaController = TextEditingController(text: nama);
    final namaBarangController = TextEditingController(text: namaBarang);
    final stokController = TextEditingController(text: stok.toString());
    final satuanController = TextEditingController(text: satuan);
    final warnaController = TextEditingController(text: warna);
    final ukuranController = TextEditingController(text: ukuran);
    final keteranganController = TextEditingController(text: keterangan);
    final formKey = GlobalKey<FormState>();
    var kategori = kategoriAwal.trim().isEmpty ? 'Celana' : kategoriAwal;
    var isSaving = false;

    try {
      final kategoriSnapshot = await FirestoreService.getKategoriBarang().first;
      final daftarKategori =
          kategoriSnapshot.docs
              .map((doc) => (doc.data()['nama'] ?? '').toString().trim())
              .where((nama) => nama.isNotEmpty)
              .toSet()
              .toList();
      if (!daftarKategori.contains('Celana')) {
        daftarKategori.insert(0, 'Celana');
      }
      if (!daftarKategori.contains(kategori)) {
        daftarKategori.insert(0, kategori);
      }

      if (!mounted) return;
      final berhasil = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => StatefulBuilder(
              builder:
                  (dialogContext, setDialogState) => AlertDialog(
                    scrollable: true,
                    title: const Text('Edit data barang'),
                    content: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: namaController,
                            decoration: const InputDecoration(
                              labelText: 'Nama',
                            ),
                          ),
                          TextFormField(
                            controller: namaBarangController,
                            decoration: const InputDecoration(
                              labelText: 'Nama Barang',
                            ),
                            validator:
                                (value) =>
                                    value == null || value.trim().isEmpty
                                        ? 'Nama barang wajib diisi'
                                        : null,
                          ),
                          TextFormField(
                            controller: stokController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Stok',
                            ),
                            validator: (value) {
                              final jumlah = int.tryParse(value?.trim() ?? '');
                              if (jumlah == null || jumlah < 0) {
                                return 'Masukkan stok 0 atau lebih';
                              }
                              return null;
                            },
                          ),
                          TextFormField(
                            controller: satuanController,
                            decoration: const InputDecoration(
                              labelText: 'Satuan',
                            ),
                            validator:
                                (value) =>
                                    value == null || value.trim().isEmpty
                                        ? 'Satuan wajib diisi'
                                        : null,
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: kategori,
                            items:
                                daftarKategori
                                    .map(
                                      (item) => DropdownMenuItem(
                                        value: item,
                                        child: Text(item),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (value) {
                              setDialogState(
                                () => kategori = value ?? kategori,
                              );
                            },
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                            ),
                          ),
                          TextFormField(
                            controller: warnaController,
                            decoration: const InputDecoration(
                              labelText: 'Warna',
                            ),
                          ),
                          TextFormField(
                            controller: ukuranController,
                            decoration: const InputDecoration(
                              labelText: 'Ukuran',
                            ),
                          ),
                          TextFormField(
                            controller: keteranganController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Keterangan',
                            ),
                          ),
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        onPressed:
                            isSaving
                                ? null
                                : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setDialogState(() => isSaving = true);
                                  try {
                                    await FirestoreService.updateBarang(
                                      barangId: barangId,
                                      nama: namaController.text,
                                      namaBarang: namaBarangController.text,
                                      stok: int.parse(
                                        stokController.text.trim(),
                                      ),
                                      satuan: satuanController.text,
                                      kategori: kategori,
                                      warna: warnaController.text,
                                      ukuran: ukuranController.text,
                                      keterangan: keteranganController.text,
                                    );
                                    if (dialogContext.mounted) {
                                      Navigator.pop(dialogContext, true);
                                    }
                                  } catch (error) {
                                    if (dialogContext.mounted) {
                                      ScaffoldMessenger.of(
                                        dialogContext,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Gagal memperbarui barang: $error',
                                          ),
                                        ),
                                      );
                                      setDialogState(() => isSaving = false);
                                    }
                                  }
                                },
                        child: const Text('Simpan'),
                      ),
                    ],
                  ),
            ),
      );
      if (berhasil == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data barang berhasil diperbarui')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat kategori barang: $error')),
        );
      }
    } finally {
      namaController.dispose();
      namaBarangController.dispose();
      stokController.dispose();
      satuanController.dispose();
      warnaController.dispose();
      ukuranController.dispose();
      keteranganController.dispose();
    }
  }

  void showEditKategoriDialog(
    BuildContext context,
    String docId,
    String kategoriSaat,
  ) {
    String tempKategori = kategoriSaat;

    showDialog(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text("Edit Kategori"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirestoreService.getKategoriBarang(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text('Gagal memuat kategori: ${snapshot.error}');
                  }
                  if (!snapshot.hasData) {
                    return const LinearProgressIndicator();
                  }

                  final kategori =
                      snapshot.data!.docs
                          .map((doc) => (doc.data()['nama'] ?? '').toString())
                          .where((nama) => nama.isNotEmpty)
                          .toSet()
                          .toList();
                  if (tempKategori.isNotEmpty &&
                      !kategori.contains(tempKategori)) {
                    kategori.insert(0, tempKategori);
                  }
                  if (!kategori.contains('Celana')) {
                    kategori.insert(0, 'Celana');
                  }

                  return DropdownButtonFormField<String>(
                    initialValue:
                        kategori.contains(tempKategori) ? tempKategori : null,
                    items:
                        kategori
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value != null) tempKategori = value;
                    },
                    decoration: const InputDecoration(labelText: "Kategori"),
                  );
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal"),
            ),
            ElevatedButton(
              onPressed: () async {
                await FirestoreService.updateBarangKategori(
                  docId,
                  tempKategori,
                );
                if (context.mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text("Simpan"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editKeterangan(
    BuildContext context,
    String barangId,
    String keteranganAwal,
  ) async {
    final controller = TextEditingController(text: keteranganAwal);
    try {
      final keterangan = await showDialog<String>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('Edit keterangan barang'),
              content: TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Keterangan'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed:
                      () => Navigator.pop(dialogContext, controller.text),
                  child: const Text('Simpan'),
                ),
              ],
            ),
      );
      if (keterangan == null) return;

      await FirestoreService.updateKeteranganBarang(
        barangId: barangId,
        keterangan: keterangan,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Keterangan berhasil diperbarui')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui keterangan: $error')),
        );
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _kurangiStok(
    BuildContext context,
    String barangId,
    String namaBarang,
    String satuan,
    int stokTersedia,
  ) async {
    final controller = TextEditingController();
    try {
      final jumlah = await showDialog<int>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: Text('Kurangi stok $namaBarang'),
              content: TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Jumlah yang dikurangi ($satuan)',
                  helperText: 'Stok tersedia: $stokTersedia $satuan',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    final value = int.tryParse(controller.text.trim());
                    if (value == null || value <= 0) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text('Masukkan jumlah lebih dari 0.'),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, value);
                  },
                  child: const Text('Kurangi'),
                ),
              ],
            ),
      );
      if (jumlah == null) return;

      await FirestoreService.kurangiStokBarang(
        barangId: barangId,
        jumlah: jumlah,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stok berhasil dikurangi')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengurangi stok: $error')),
        );
      }
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthService.isKonveksi()) {
      return const Scaffold(
        body: Center(child: Text('Anda tidak punya akses')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Stok Barang"),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: "Download Excel",
            onPressed: () => _downloadExcel(context),
          ),
          IconButton(
            icon: const Icon(Icons.upload),
            tooltip: "Upload Excel",
            onPressed: () => _uploadExcel(context),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService.logout();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => LoginPage()),
                  (_) => false,
                );
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirestoreService.getBarang(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("Belum ada barang"));
          }

          return SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 1200,
                  child: Table(
                    border: TableBorder.all(
                      color: Colors.grey.shade300,
                      width: 1,
                    ),
                    columnWidths: const {
                      0: FlexColumnWidth(0.8),
                      1: FlexColumnWidth(2),
                      2: FlexColumnWidth(1.7),
                      3: FlexColumnWidth(1.2),
                      4: FlexColumnWidth(1.2),
                      5: FlexColumnWidth(1.2),
                      6: FlexColumnWidth(1.2),
                      7: FlexColumnWidth(2),
                      8: FlexColumnWidth(1.3),
                    },
                    children: [
                      // HEADER
                      TableRow(
                        decoration: BoxDecoration(color: Colors.blue.shade700),
                        children: [
                          _buildHeaderCell('No'),
                          _buildHeaderCell('Nama Barang'),
                          _buildHeaderCell('Kategori'),
                          _buildHeaderCell('Jumlah'),
                          _buildHeaderCell('Satuan'),
                          _buildHeaderCell('Warna'),
                          _buildHeaderCell('Ukuran'),
                          _buildHeaderCell('Keterangan'),
                          _buildHeaderCell('Aksi'),
                        ],
                      ),
                      // DATA ROWS
                      ...snapshot.data!.docs.asMap().entries.map((entry) {
                        final index = entry.key;
                        final doc = entry.value;
                        final data = doc.data() as Map<String, dynamic>;
                        final stok = (data['stok'] as num? ?? 0).toInt();
                        final satuan = (data['satuan'] ?? 'pcs').toString();
                        final kategori = (data['kategori'] ?? '-').toString();
                        final warna = (data['warna'] ?? '-').toString();
                        final ukuran = (data['ukuran'] ?? '-').toString();
                        final namaBarang =
                            (data['nama_barang'] ?? '-').toString();
                        final keterangan =
                            (data['keterangan'] ?? '').toString();
                        final isAlternate = index % 2 == 0;

                        return TableRow(
                          decoration: BoxDecoration(
                            color:
                                isAlternate
                                    ? Colors.grey.shade50
                                    : Colors.white,
                          ),
                          children: [
                            _buildDataCell(
                              (index + 1).toString(),
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(namaBarang),
                            GestureDetector(
                              onTap:
                                  _canManageStock
                                      ? () => showEditKategoriDialog(
                                        context,
                                        doc.id,
                                        kategori,
                                      )
                                      : null,
                              child: _buildDataCell(
                                kategori,
                                textAlign: TextAlign.center,
                                isClickable: _canManageStock,
                              ),
                            ),
                            _buildDataCell(
                              stok.toString(),
                              textAlign: TextAlign.center,
                            ),
                            _buildDataCell(satuan, textAlign: TextAlign.center),
                            _buildDataCell(warna, textAlign: TextAlign.center),
                            _buildDataCell(ukuran, textAlign: TextAlign.center),
                            GestureDetector(
                              onTap:
                                  _canManageStock
                                      ? () => _editKeterangan(
                                        context,
                                        doc.id,
                                        keterangan,
                                      )
                                      : null,
                              child: _buildDataCell(
                                keterangan.isEmpty ? '-' : keterangan,
                                isClickable: _canManageStock,
                              ),
                            ),
                            _canManageStock
                                ? Wrap(
                                  spacing: 0,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit barang',
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed:
                                          () => _editBarang(
                                            barangId: doc.id,
                                            nama:
                                                (data['nama'] ?? '').toString(),
                                            namaBarang:
                                                namaBarang == '-'
                                                    ? ''
                                                    : namaBarang,
                                            stok: stok,
                                            satuan: satuan,
                                            kategoriAwal: kategori,
                                            warna: warna == '-' ? '' : warna,
                                            ukuran: ukuran == '-' ? '' : ukuran,
                                            keterangan: keterangan,
                                          ),
                                    ),
                                    IconButton(
                                      tooltip: 'Kurangi stok',
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                      onPressed:
                                          () => _kurangiStok(
                                            context,
                                            doc.id,
                                            namaBarang,
                                            satuan,
                                            stok,
                                          ),
                                    ),
                                  ],
                                )
                                : const SizedBox.shrink(),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () => BarangDialogHelper.showTambahBarangDialog(context),
      ),
    );
  }

  // ================= HELPER WIDGETS =================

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

  Widget _buildDataCell(
    String text, {
    TextAlign textAlign = TextAlign.left,
    bool isClickable = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: isClickable ? Colors.blue : Colors.black,
          decoration:
              isClickable ? TextDecoration.underline : TextDecoration.none,
        ),
        textAlign: textAlign,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  // ================= DOWNLOAD EXCEL =================
  Future<void> _downloadExcel(BuildContext context) async {
    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Mengunduh file Excel...')));
      await ExportService.exportStokBarangToExcel();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File Excel berhasil diunduh')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ================= UPLOAD EXCEL =================
  Future<void> _uploadExcel(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result == null) return;

      final bytes = result.files.first.bytes;
      if (bytes == null) throw Exception('Gagal membaca file');

      // Tampilkan dialog konfirmasi
      if (!context.mounted) return;
      showDialog(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Konfirmasi Import'),
              content: const Text(
                'File Excel akan diproses. Barang yang ada akan diupdate, barang baru akan ditambahkan.\n\n'
                'Format Excel: Nama Barang | Stok | Satuan | Kategori',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    if (!mounted) return;
                    await _processExcelImport(context, bytes);
                  },
                  child: const Text('Lanjutkan'),
                ),
              ],
            ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ================= PROCESS EXCEL IMPORT =================
  Future<void> _processExcelImport(
    BuildContext context,
    Uint8List bytes,
  ) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Memproses file Excel...'),
          duration: Duration(minutes: 1),
        ),
      );

      final result = await FirestoreService.importStokDariExcel(bytes);

      if (!context.mounted) return;

      final berhasil = result['berhasil'] as int;
      final gagal = result['gagal'] as int;
      final errors = result['errors'] as List<String>;

      showDialog(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Hasil Import'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Berhasil: $berhasil',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Gagal: $gagal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: gagal > 0 ? Colors.red : Colors.grey,
                      ),
                    ),
                    if (errors.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Error Details:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.red[200]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children:
                              errors.take(5).map((error) {
                                return Text(
                                  '• $error',
                                  style: const TextStyle(fontSize: 12),
                                );
                              }).toList(),
                        ),
                      ),
                      if (errors.length > 5)
                        Text(
                          '... dan ${errors.length - 5} error lainnya',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ],
            ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import selesai: $berhasil berhasil, $gagal gagal'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }
}
