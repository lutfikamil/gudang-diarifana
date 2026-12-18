import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../services/firestore_service.dart';

class PengaturanKategoriPage extends StatelessWidget {
  const PengaturanKategoriPage({super.key});

  void _showMessage(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showKategoriDialog(
    BuildContext context, {
    String? kategoriId,
    String namaAwal = '',
  }) async {
    final controller = TextEditingController(text: namaAwal);
    final formKey = GlobalKey<FormState>();

    try {
      final nama = await showDialog<String>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: Text(
                kategoriId == null ? 'Tambah kategori' : 'Edit kategori',
              ),
              content: Form(
                key: formKey,
                child: TextFormField(
                  controller: controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nama kategori'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama kategori wajib diisi';
                    }
                    return null;
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(dialogContext, controller.text.trim());
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            ),
      );

      if (nama == null) return;
      final existing = await FirestoreService.getKategoriBarang().first;
      final normalizedNama = nama.toLowerCase();
      final isDuplicate = existing.docs.any((doc) {
        final namaKategori = (doc.data()['nama'] ?? '').toString().trim();
        return doc.id != kategoriId &&
            namaKategori.toLowerCase() == normalizedNama;
      });
      if (isDuplicate) {
        if (!context.mounted) return;
        _showMessage(context, 'Kategori "$nama" sudah ada');
        return;
      }

      if (kategoriId == null) {
        await FirestoreService.tambahKategoriBarang(nama);
      } else {
        await FirestoreService.updateKategoriBarang(
          kategoriId: kategoriId,
          nama: nama,
        );
      }
      if (!context.mounted) return;
      _showMessage(context, 'Kategori berhasil disimpan');
    } catch (error) {
      if (!context.mounted) return;
      _showMessage(context, 'Gagal menyimpan kategori: $error');
    } finally {
      controller.dispose();
    }
  }

  Future<void> _hapusKategori(
    BuildContext context,
    String kategoriId,
    String nama,
  ) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Hapus kategori?'),
            content: Text('Kategori "$nama" akan dihapus dari pilihan.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
    );

    if (konfirmasi == true) {
      try {
        await FirestoreService.hapusKategoriBarang(kategoriId);
        if (!context.mounted) return;
        _showMessage(context, 'Kategori berhasil dihapus');
      } catch (error) {
        if (!context.mounted) return;
        _showMessage(context, 'Gagal menghapus kategori: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Kategori')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirestoreService.getKategoriBarang(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat kategori:\n${snapshot.error}'),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final kategori = snapshot.data?.docs ?? [];
          if (kategori.isEmpty) {
            return const Center(
              child: Text(
                'Belum ada kategori. Tambahkan kategori terlebih dahulu.',
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: kategori.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final doc = kategori[index];
              final nama = (doc.data()['nama'] ?? '').toString();
              return ListTile(
                title: Text(nama),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Edit kategori',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed:
                          () => _showKategoriDialog(
                            context,
                            kategoriId: doc.id,
                            namaAwal: nama,
                          ),
                    ),
                    IconButton(
                      tooltip: 'Hapus kategori',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _hapusKategori(context, doc.id, nama),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Tambah kategori',
        onPressed: () => _showKategoriDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}
