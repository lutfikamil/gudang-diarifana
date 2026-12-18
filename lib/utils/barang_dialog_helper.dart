import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/firestore_service.dart';

class BarangDialogHelper {
  static const List<String> daftarSatuan = ['pcs', 'kodi'];
  static const String kategoriDefault = 'Celana';

  static Future<void> showTambahBarangDialog(BuildContext context) async {
    final namaController = TextEditingController();
    final namaBarangController = TextEditingController();
    final stokController = TextEditingController();
    var satuan = 'pcs';
    String? selectedKategori = kategoriDefault;

    try {
      await showDialog<void>(
        context: context,
        builder:
            (dialogContext) => StatefulBuilder(
              builder: (dialogContext, setDialogState) {
                return AlertDialog(
                  title: const Text("Tambah Barang"),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: namaController,
                        decoration: const InputDecoration(labelText: "Nama"),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: namaBarangController,
                        decoration: const InputDecoration(
                          labelText: "Nama Barang",
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: stokController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        enableInteractiveSelection: false,
                        decoration: const InputDecoration(labelText: "Jumlah"),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: satuan,
                        items:
                            daftarSatuan
                                .map(
                                  (item) => DropdownMenuItem(
                                    value: item,
                                    child: Text(item),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => satuan = value);
                          }
                        },
                        decoration: const InputDecoration(labelText: "Satuan"),
                      ),
                      const SizedBox(height: 8),
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirestoreService.getKategoriBarang(),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Text(
                              'Gagal memuat kategori: ${snapshot.error}',
                            );
                          }
                          if (!snapshot.hasData) {
                            return const LinearProgressIndicator();
                          }

                          final kategori =
                              snapshot.data!.docs
                                  .map(
                                    (doc) =>
                                        (doc.data()['nama'] ?? '').toString(),
                                  )
                                  .where((nama) => nama.isNotEmpty)
                                  .toList();
                          if (!kategori.contains(kategoriDefault)) {
                            kategori.insert(0, kategoriDefault);
                          }

                          return DropdownButtonFormField<String>(
                            initialValue:
                                kategori.contains(selectedKategori)
                                    ? selectedKategori
                                    : null,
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
                              setDialogState(() => selectedKategori = value);
                            },
                            decoration: const InputDecoration(
                              labelText: "Kategori",
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text("Batal"),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final namaBarang = namaBarangController.text.trim();
                        final stok = int.tryParse(stokController.text.trim());
                        if (namaBarang.isEmpty || stok == null || stok < 0) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Nama barang wajib diisi dan stok harus 0 atau lebih.',
                              ),
                            ),
                          );
                          return;
                        }

                        if (selectedKategori == null) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(
                              content: Text('Pilih kategori terlebih dahulu'),
                            ),
                          );
                          return;
                        }

                        try {
                          await FirestoreService.tambahBarang(
                            nama: namaController.text.trim(),
                            namaBarang: namaBarang,
                            stok: stok,
                            satuan: satuan,
                            kategori: selectedKategori!,
                          );

                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                        } catch (error) {
                          if (dialogContext.mounted) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text('Gagal menambah barang: $error'),
                              ),
                            );
                          }
                        }
                      },
                      child: const Text("Simpan"),
                    ),
                  ],
                );
              },
            ),
      );
    } finally {
      namaController.dispose();
      namaBarangController.dispose();
      stokController.dispose();
    }
  }
}
