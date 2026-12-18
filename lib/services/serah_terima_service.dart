import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SerahTerimaService {
  SerahTerimaService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _master =>
      _db.collection('master_barang');
  static CollectionReference<Map<String, dynamic>> get _terima =>
      _db.collection('penerimaan_produksi');
  static CollectionReference<Map<String, dynamic>> get _serah =>
      _db.collection('pengembalian_produksi');

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchMaster() =>
      _master.orderBy('nama').snapshots();
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchTerima() =>
      _terima.orderBy('tanggal', descending: true).snapshots();
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchSerah() =>
      _serah.orderBy('tanggal', descending: true).snapshots();

  static Future<void> saveMaster({
    String? id,
    required String nama,
    required String ukuran,
    required int hargaPerPcs,
    required int tarifOngkosPerPcs,
  }) async {
    final data = <String, dynamic>{
      'nama': nama.trim(),
      'ukuran': ukuran.trim(),
      'hargaPerPcs': hargaPerPcs,
      'tarifOngkosPerPcs': tarifOngkosPerPcs,
      'active': true,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (id == null) {
      data['createdAt'] = FieldValue.serverTimestamp();
      await _master.add(data);
    } else {
      await _master.doc(id).update(data);
    }
  }

  static Future<void> setMasterActive(String id, bool active) => _master
      .doc(id)
      .update({'active': active, 'updatedAt': FieldValue.serverTimestamp()});

  static Future<void> createTerima({
    required Map<String, dynamic> master,
    required int jumlah,
    required String warnaMode,
    required String warnaKeterangan,
    required String keterangan,
    required DateTime tanggal,
  }) async {
    if (jumlah <= 0) throw ArgumentError('Jumlah harus lebih dari nol.');
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');
    await _terima.add({
      'tanggal': Timestamp.fromDate(tanggal),
      'masterBarangId': master['id'],
      'namaBarangSnapshot': master['nama'],
      'ukuranSnapshot': master['ukuran'],
      'jumlahDiterima': jumlah,
      'warnaModeSnapshot': warnaMode,
      'warnaKeteranganSnapshot': warnaKeterangan.trim(),
      'jumlahBarangJadi': 0,
      'jumlahRusak': 0,
      'jumlahKurang': 0,
      'hargaPerPcsSnapshot': master['hargaPerPcs'],
      'tarifOngkosPerPcsSnapshot': master['tarifOngkosPerPcs'],
      'keterangan': keterangan.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': user.uid,
    });
  }

  static Future<void> createTerimaBatch({
    required List<Map<String, dynamic>> items,
    required DateTime tanggal,
    required String keterangan,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Tambahkan minimal satu jenis barang.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');
    final batch = _db.batch();
    final batchId = _db.collection('batch_serah_terima').doc().id;
    for (final item in items) {
      final qty = (item['jumlah'] as num?)?.toInt() ?? 0;
      if (qty <= 0) {
        throw ArgumentError('Jumlah setiap barang harus lebih dari nol.');
      }
      final ref = _terima.doc();
      batch.set(ref, {
        'batchId': batchId,
        'tanggal': Timestamp.fromDate(tanggal),
        'masterBarangId': item['masterBarangId'],
        'namaBarangSnapshot': item['nama'],
        'ukuranSnapshot': item['ukuran'],
        'jumlahDiterima': qty,
        'warnaModeSnapshot': (item['warnaMode'] ?? 'satu').toString(),
        'warnaKeteranganSnapshot': (item['warnaKeterangan'] ?? '')
            .toString()
            .trim(),
        'jumlahBarangJadi': 0,
        'jumlahRusak': 0,
        'jumlahKurang': 0,
        'hargaPerPcsSnapshot': item['hargaPerPcs'] ?? 0,
        'tarifOngkosPerPcsSnapshot': item['tarifOngkosPerPcs'] ?? 0,
        'keterangan': keterangan.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': user.uid,
      });
    }
    await batch.commit();
  }

  static Future<void> updateTerima({
    required String id,
    required Map<String, dynamic> master,
    required int jumlah,
    required String warnaMode,
    required String warnaKeterangan,
    required String keterangan,
    required DateTime tanggal,
  }) async {
    if (jumlah <= 0) throw ArgumentError('Jumlah harus lebih dari nol.');
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');
    final ref = _terima.doc(id);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Transaksi Terima tidak ditemukan.');
      final d = snap.data()!;
      final accounted =
          (d['jumlahBarangJadi'] as num? ?? 0).toInt() +
          (d['jumlahRusak'] as num? ?? 0).toInt() +
          (d['jumlahKurang'] as num? ?? 0).toInt();
      if (jumlah < accounted) {
        throw StateError(
          'Jumlah diterima tidak boleh lebih kecil dari jumlah yang sudah diproses ($accounted pcs).',
        );
      }
      if (accounted > 0 &&
          (master['id'] != d['masterBarangId'] ||
              master['nama'] != d['namaBarangSnapshot'] ||
              master['ukuran'] != d['ukuranSnapshot'] ||
              master['hargaPerPcs'] != d['hargaPerPcsSnapshot'] ||
              master['tarifOngkosPerPcs'] != d['tarifOngkosPerPcsSnapshot'])) {
        throw StateError(
          'Identitas barang dan tarif tidak dapat diganti karena sudah ada transaksi pengembalian. Koreksi jumlah, tanggal, warna, atau keterangan saja.',
        );
      }
      tx.update(ref, {
        'masterBarangId': master['id'],
        'namaBarangSnapshot': master['nama'],
        'ukuranSnapshot': master['ukuran'],
        'jumlahDiterima': jumlah,
        'warnaModeSnapshot': warnaMode,
        'warnaKeteranganSnapshot': warnaKeterangan.trim(),
        'hargaPerPcsSnapshot': master['hargaPerPcs'],
        'tarifOngkosPerPcsSnapshot': master['tarifOngkosPerPcs'],
        'keterangan': keterangan.trim(),
        'tanggal': Timestamp.fromDate(tanggal),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.uid,
      });
    });
  }

  static Future<void> createSerahBatch({
    required List<Map<String, dynamic>> items,
    required DateTime tanggal,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Tambahkan minimal satu jenis barang.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');

    // Satu transaksi Terima boleh dipecah menjadi beberapa baris warna.
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      final id = item['penerimaanId']?.toString() ?? '';
      if (id.isEmpty) {
        throw ArgumentError('Pilih transaksi Terima pada setiap baris.');
      }
      final good = (item['jumlahBarangJadi'] as num?)?.toInt() ?? 0;
      final reject = (item['jumlahRusak'] as num?)?.toInt() ?? 0;
      final short = (item['jumlahKurang'] as num?)?.toInt() ?? 0;
      if ([good, reject, short].any((v) => v < 0) ||
          good + reject + short <= 0) {
        throw ArgumentError('Jumlah per barang tidak valid.');
      }
      grouped.putIfAbsent(id, () => []).add(item);
    }

    await _db.runTransaction((tx) async {
      final refs = <String, DocumentReference<Map<String, dynamic>>>{};
      final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      // Baca dokumen sumber satu kali sebelum mulai menulis.
      for (final id in grouped.keys) {
        final ref = _terima.doc(id);
        refs[id] = ref;
        snapshots[id] = await tx.get(ref);
      }

      final receivedById = <String, int>{};
      for (final entry in grouped.entries) {
        final id = entry.key;
        final snap = snapshots[id]!;
        if (!snap.exists) {
          throw StateError('Salah satu transaksi Terima tidak ditemukan.');
        }
        final d = snap.data()!;
        final received = (d['jumlahDiterima'] as num? ?? 0).toInt();
        final oldAccounted =
            (d['jumlahBarangJadi'] as num? ?? 0).toInt() +
            (d['jumlahRusak'] as num? ?? 0).toInt() +
            (d['jumlahKurang'] as num? ?? 0).toInt();
        final remaining = received - oldAccounted;
        receivedById[id] = received;
        final total = entry.value.fold<int>(
          0,
          (total, item) =>
              total +
              ((item['jumlahBarangJadi'] as num?)?.toInt() ?? 0) +
              ((item['jumlahRusak'] as num?)?.toInt() ?? 0) +
              ((item['jumlahKurang'] as num?)?.toInt() ?? 0),
        );
        if (total > remaining) {
          throw StateError(
            'Jumlah Serah ${d['namaBarangSnapshot']} melebihi sisa Terima '
            '(${remaining < 0 ? 0 : remaining} pcs). '
            'Total seluruh baris Serah untuk penerimaan ini tidak boleh melebihi jumlah Terima.',
          );
        }
      }

      // Akumulasi kuantitas pada dokumen Terima dilakukan satu kali.
      for (final entry in grouped.entries) {
        final id = entry.key;
        final d = snapshots[id]!.data()!;
        int sumField(String field) => entry.value.fold<int>(
          0,
          (total, item) => total + ((item[field] as num?)?.toInt() ?? 0),
        );
        tx.update(refs[id]!, {
          'jumlahBarangJadi':
              (d['jumlahBarangJadi'] as num? ?? 0).toInt() +
              sumField('jumlahBarangJadi'),
          'jumlahRusak':
              (d['jumlahRusak'] as num? ?? 0).toInt() + sumField('jumlahRusak'),
          'jumlahKurang':
              (d['jumlahKurang'] as num? ?? 0).toInt() +
              sumField('jumlahKurang'),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // Setiap baris dibuat sebagai Serah/Ongkos tersendiri agar warna berbeda.
      for (final item in items) {
        final id = item['penerimaanId'].toString();
        final d = snapshots[id]!.data()!;
        final received = receivedById[id] ?? 0;
        final good = (item['jumlahBarangJadi'] as num?)?.toInt() ?? 0;
        final reject = (item['jumlahRusak'] as num?)?.toInt() ?? 0;
        final short = (item['jumlahKurang'] as num?)?.toInt() ?? 0;
        final note = (item['keteranganSelisih'] ?? '').toString().trim();
        final color = (item['warnaKeterangan'] ?? '').toString().trim();
        final tariff = (d['tarifOngkosPerPcsSnapshot'] as num? ?? 0).toInt();
        final paidQty = good + reject;
        // Jumlah lebih selalu nol karena validasi batas Terima di atas.
        final returnRef = _serah.doc();
        final savedColor = color.isNotEmpty
            ? color
            : (d['warnaKeteranganSnapshot'] ?? '');

        tx.set(returnRef, {
          'batchId': 'multi-${returnRef.id}',
          'penerimaanId': id,
          'tanggal': Timestamp.fromDate(tanggal),
          'namaBarangSnapshot': d['namaBarangSnapshot'],
          'ukuranSnapshot': d['ukuranSnapshot'],
          'warnaKeteranganSnapshot': savedColor,
          'hargaPerPcsSnapshot': d['hargaPerPcsSnapshot'] ?? 0,
          // Simpan jumlah penerimaan sebagai snapshot agar kolom Diterima
          // pada tab Serah tetap tampil walau dokumen Terima diarsipkan/dihapus.
          'jumlahDiterimaSnapshot': received,
          'jumlahBarangJadi': good,
          'jumlahRusak': reject,
          'jumlahKurang': short,
          'jumlahLebih': 0,
          'jumlahSelisih': 0,
          'tarifOngkosPerPcsSnapshot': tariff,
          'totalOngkos': paidQty * tariff,
          'keteranganSelisih': note,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': user.uid,
        });
        tx.set(_db.collection('ongkos').doc(returnRef.id), {
          'serahId': returnRef.id,
          'penerimaanId': id,
          'tanggal': Timestamp.fromDate(tanggal),
          'namaBarangSnapshot': d['namaBarangSnapshot'],
          'ukuranSnapshot': d['ukuranSnapshot'],
          'warnaKeteranganSnapshot': savedColor,
          'jumlah': paidQty,
          'jumlahLayak': good,
          'jumlahRijek': reject,
          'tarifPerPcsSnapshot': tariff,
          'totalOngkos': paidQty * tariff,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': user.uid,
        });
      }
    });
  }

  static Future<void> updateSerah({
    required String id,
    required int jumlahBarangJadi,
    required int jumlahRusak,
    required int jumlahKurang,
    required String keteranganSelisih,
    required String warnaKeterangan,
    required DateTime tanggal,
  }) async {
    if ([jumlahBarangJadi, jumlahRusak, jumlahKurang].any((v) => v < 0) ||
        jumlahBarangJadi + jumlahRusak + jumlahKurang <= 0) {
      throw ArgumentError('Jumlah tidak valid.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');
    final returnRef = _serah.doc(id);
    await _db.runTransaction((tx) async {
      final oldSnap = await tx.get(returnRef);
      if (!oldSnap.exists) throw StateError('Transaksi Serah tidak ditemukan.');
      final old = oldSnap.data()!;
      final receiptRef = _terima.doc(old['penerimaanId'] as String);
      final receiptSnap = await tx.get(receiptRef);
      if (!receiptSnap.exists) {
        throw StateError('Transaksi Terima asal tidak ditemukan.');
      }
      final receipt = receiptSnap.data()!;
      final oldGood = (old['jumlahBarangJadi'] as num? ?? 0).toInt();
      final oldReject = (old['jumlahRusak'] as num? ?? 0).toInt();
      final oldShort = (old['jumlahKurang'] as num? ?? 0).toInt();
      final currentGood = (receipt['jumlahBarangJadi'] as num? ?? 0).toInt();
      final currentReject = (receipt['jumlahRusak'] as num? ?? 0).toInt();
      final currentShort = (receipt['jumlahKurang'] as num? ?? 0).toInt();
      final nextGood = currentGood - oldGood + jumlahBarangJadi;
      final nextReject = currentReject - oldReject + jumlahRusak;
      final nextShort = currentShort - oldShort + jumlahKurang;
      final received = (receipt['jumlahDiterima'] as num? ?? 0).toInt();
      final total = jumlahBarangJadi + jumlahRusak + jumlahKurang;
      final remainingWithoutThis =
          received -
          (currentGood +
              currentReject +
              currentShort +
              oldGood -
              oldReject -
              oldShort);
      if (total > remainingWithoutThis) {
        throw StateError(
          'Jumlah Serah melebihi sisa Terima '
          '(${remainingWithoutThis < 0 ? 0 : remainingWithoutThis} pcs). '
          'Kurangi jumlah sebelum menyimpan.',
        );
      }
      final note = keteranganSelisih.trim();
      final tariff = (receipt['tarifOngkosPerPcsSnapshot'] as num? ?? 0)
          .toInt();
      final enteredColor = warnaKeterangan.trim();
      final existingColor =
          (old['warnaKeteranganSnapshot'] ??
                  receipt['warnaKeteranganSnapshot'] ??
                  '')
              .toString()
              .trim();
      final color = enteredColor.isNotEmpty ? enteredColor : existingColor;
      final paidQty = jumlahBarangJadi + jumlahRusak;
      final diff = total > remainingWithoutThis
          ? total - remainingWithoutThis
          : 0;
      tx.update(receiptRef, {
        if ((receipt['warnaKeteranganSnapshot'] ?? '')
                .toString()
                .trim()
                .isEmpty &&
            color.isNotEmpty)
          'warnaKeteranganSnapshot': color,
        'jumlahBarangJadi': nextGood,
        'jumlahRusak': nextReject,
        'jumlahKurang': nextShort,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(returnRef, {
        'jumlahDiterimaSnapshot': received,
        'jumlahBarangJadi': jumlahBarangJadi,
        'jumlahRusak': jumlahRusak,
        'jumlahKurang': jumlahKurang,
        'jumlahLebih': diff,
        'jumlahSelisih': diff,
        'warnaKeteranganSnapshot': color,
        'totalOngkos': paidQty * tariff,
        'keteranganSelisih': note,
        'tanggal': Timestamp.fromDate(tanggal),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.uid,
      });
      tx.set(_db.collection('ongkos').doc(id), {
        'jumlah': paidQty,
        'jumlahLayak': jumlahBarangJadi,
        'jumlahRijek': jumlahRusak,
        'warnaKeteranganSnapshot': color,
        'totalOngkos': paidQty * tariff,
        'tanggal': Timestamp.fromDate(tanggal),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.uid,
      }, SetOptions(merge: true));
    });
  }

  static Future<void> createSerah({
    required String penerimaanId,
    required int jumlahBarangJadi,
    required int jumlahRusak,
    required int jumlahKurang,
    required String keteranganSelisih,
    required DateTime tanggal,
  }) async {
    if (jumlahBarangJadi < 0 || jumlahRusak < 0 || jumlahKurang < 0) {
      throw ArgumentError('Jumlah tidak boleh negatif.');
    }
    final accounted = jumlahBarangJadi + jumlahRusak + jumlahKurang;
    if (accounted <= 0) {
      throw ArgumentError('Isi minimal salah satu jumlah barang.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');

    final receiptRef = _terima.doc(penerimaanId);
    final returnRef = _serah.doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(receiptRef);
      if (!snapshot.exists) throw StateError('Data Terima tidak ditemukan.');
      final data = snapshot.data()!;
      final received = (data['jumlahDiterima'] as num?)?.toInt() ?? 0;
      final finishedBefore = (data['jumlahBarangJadi'] as num?)?.toInt() ?? 0;
      final damagedBefore = (data['jumlahRusak'] as num?)?.toInt() ?? 0;
      final shortBefore = (data['jumlahKurang'] as num?)?.toInt() ?? 0;
      final accountedBefore = finishedBefore + damagedBefore + shortBefore;
      final remaining = received - accountedBefore;

      if (accounted > remaining) {
        throw StateError(
          'Jumlah Serah melebihi sisa Terima '
          '(${remaining < 0 ? 0 : remaining} pcs). '
          'Kurangi jumlah sebelum menyimpan.',
        );
      }

      final tariff = (data['tarifOngkosPerPcsSnapshot'] as num?)?.toInt() ?? 0;
      // Barang layak dan rijek sama-sama merupakan hasil kerja berbayar.
      final jumlahDibayar = jumlahBarangJadi + jumlahRusak;
      final totalOngkos = jumlahDibayar * tariff;
      const jumlahSelisih = 0;
      transaction.update(receiptRef, {
        'jumlahBarangJadi': finishedBefore + jumlahBarangJadi,
        'jumlahRusak': damagedBefore + jumlahRusak,
        'jumlahKurang': shortBefore + jumlahKurang,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(returnRef, {
        'penerimaanId': penerimaanId,
        'tanggal': Timestamp.fromDate(tanggal),
        'namaBarangSnapshot': data['namaBarangSnapshot'],
        'ukuranSnapshot': data['ukuranSnapshot'],
        'hargaPerPcsSnapshot': data['hargaPerPcsSnapshot'] ?? 0,
        'jumlahDiterimaSnapshot': received,
        'jumlahBarangJadi': jumlahBarangJadi,
        'jumlahRusak': jumlahRusak,
        'jumlahKurang': jumlahKurang,
        'jumlahLebih': jumlahSelisih,
        'jumlahSelisih': jumlahSelisih,
        'tarifOngkosPerPcsSnapshot': tariff,
        'totalOngkos': totalOngkos,
        'keteranganSelisih': keteranganSelisih.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': user.uid,
      });
      // Satu dokumen ongkos dengan ID yang sama memastikan relasi 1:1
      // dan mencegah ongkos ganda untuk transaksi Serah yang sama.
      transaction.set(_db.collection('ongkos').doc(returnRef.id), {
        'serahId': returnRef.id,
        'penerimaanId': penerimaanId,
        'tanggal': Timestamp.fromDate(tanggal),
        'namaBarangSnapshot': data['namaBarangSnapshot'],
        'ukuranSnapshot': data['ukuranSnapshot'],
        'jumlah': jumlahDibayar,
        'jumlahLayak': jumlahBarangJadi,
        'jumlahRijek': jumlahRusak,
        'tarifPerPcsSnapshot': tariff,
        'totalOngkos': totalOngkos,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': user.uid,
      });
    });
  }
}
