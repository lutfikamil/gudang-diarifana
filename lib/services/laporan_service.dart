import 'package:cloud_firestore/cloud_firestore.dart';

class LaporanService {
  final _db = FirebaseFirestore.instance;

  Future<Map<String, dynamic>> _detailBarang(Map<String, dynamic> data) async {
    Map<String, dynamic> barang = {};
    final barangId = data['barangId']?.toString();
    if (barangId != null && barangId.isNotEmpty) {
      final snapshot = await _db.collection('barang').doc(barangId).get();
      barang = snapshot.data() ?? {};
    }
    return {
      'warna': data['warna'] ?? barang['warna'] ?? '-',
      'ukuran': data['ukuran'] ?? barang['ukuran'] ?? '-',
    };
  }

  // ================= BARANG MASUK =================
  Future<List<Map<String, dynamic>>> getLaporanMasuk(
    Timestamp startTs,
    Timestamp endTs,
  ) async {
    final List<Map<String, dynamic>> result = [];
    final snapMasuk =
        await _db
            .collection('barang_masuk')
            .where('waktu', isGreaterThanOrEqualTo: startTs)
            .where('waktu', isLessThanOrEqualTo: endTs)
            .orderBy('waktu', descending: true)
            .get();

    for (final doc in snapMasuk.docs) {
      final data = doc.data();
      final detail = await _detailBarang(data);
      result.add({
        'namaBarang': data['nama_barang'] ?? data['namaBarang'] ?? '-',
        'jumlah': data['jumlah'] ?? 0,
        'konveksi': data['konveksi'] ?? '-',
        'warna': detail['warna'],
        'ukuran': detail['ukuran'],
        'bahanDiserahkan': data['bahanDiserahkan'] ?? '-',
        'user': data['email'] ?? '-',
        'waktu': (data['waktu'] as Timestamp).toDate(),
        'tipe': 'Manual',
      });
    }

    // Data pesanan lama tetap dibaca jika masih ada di Firestore.
    final snapPesanan =
        await _db
            .collection('pesanan')
            .where('jumlahDiterima', isGreaterThan: 0)
            .get();

    for (final doc in snapPesanan.docs) {
      final data = doc.data();
      final waktu =
          (data['tanggalPesanan'] as Timestamp?)?.toDate() ??
          (data['createdAt'] as Timestamp).toDate();
      if (!waktu.isBefore(startTs.toDate()) && !waktu.isAfter(endTs.toDate())) {
        result.add({
          'namaBarang': data['nama_barang'] ?? data['namaBarang'] ?? '-',
          'jumlah': data['jumlahDiterima'] ?? 0,
          'warna': data['warna'] ?? '-',
          'ukuran': data['ukuran'] ?? '-',
          'user': data['email'] ?? '-',
          'waktu': waktu,
          'tipe': 'Pesanan',
        });
      }
    }

    result.sort(
      (a, b) => (b['waktu'] as DateTime).compareTo(a['waktu'] as DateTime),
    );
    return result;
  }

  // ================= BARANG KELUAR =================
  Future<List<Map<String, dynamic>>> getLaporanKeluar(
    Timestamp startTs,
    Timestamp endTs,
  ) async {
    final snap =
        await _db
            .collection('barang_keluar')
            .where('waktu', isGreaterThanOrEqualTo: startTs)
            .where('waktu', isLessThanOrEqualTo: endTs)
            .orderBy('waktu')
            .get();

    final List<Map<String, dynamic>> result = [];
    for (final doc in snap.docs) {
      final data = doc.data();
      final detail = await _detailBarang(data);
      result.add({
        'namaBarang': data['nama_barang'] ?? data['namaBarang'] ?? '-',
        'jumlah': data['jumlah'] ?? 0,
        'konveksi': data['konveksi'] ?? '-',
        'warna': detail['warna'],
        'ukuran': detail['ukuran'],
        'user': data['user'] ?? data['email'] ?? '-',
        'waktu': (data['waktu'] as Timestamp).toDate(),
        'tipe': 'Keluar',
      });
    }
    return result;
  }
}
